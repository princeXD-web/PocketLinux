import Foundation
import SwiftUI
import Darwin

/// Runs the pinned TCTI-enabled QEMU framework in-process.
/// TCTI is selected so the guest does not depend on an iOS JIT entitlement.
@MainActor
final class QEMUVirtualMachineEngine: VirtualMachineEngine {
    let display = GuestDisplayModel()

    private var socketDirectory: URL?
    private var consoleFileDescriptor: Int32 = -1
    private var isRunning = false

    func start(profile: VirtualMachineProfile, diskURL: URL) async throws {
        guard !isRunning else { return }

        let bundle = Bundle.main.bundleURL
        let resources = Bundle.main.resourceURL ?? bundle
        let frameworkURL = bundle
            .appendingPathComponent("Frameworks", isDirectory: true)
            .appendingPathComponent("qemu-x86_64-softmmu.framework", isDirectory: true)
        let frameworkBundle = Bundle(url: frameworkURL)
        // QEMU is loaded with dlopen(), not launched as a process. Framework
        // binaries only need to be readable; requiring the Unix executable bit
        // incorrectly rejects a valid embedded dynamic framework.
        let qemuCandidates = [
            frameworkBundle?.executableURL,
            frameworkURL.appendingPathComponent("qemu-x86_64-softmmu"),
            resources.appendingPathComponent("QEMU/qemu-x86_64-softmmu.framework/qemu-x86_64-softmmu")
        ].compactMap { $0 }
        guard let qemuImage = qemuCandidates.first(where: {
            FileManager.default.isReadableFile(atPath: $0.path)
        }) else {
            let attempted = qemuCandidates.map(\\.path).joined(separator: "\\n")
            throw QEMUEngineError.missingResource(
                "The embedded QEMU framework binary cannot be read. Checked:\\n\\(attempted)"
            )
        }
        let kernel = resources.appendingPathComponent("bzImage")
        let initrd = resources.appendingPathComponent("initrd.img")
        guard FileManager.default.fileExists(atPath: kernel.path),
              FileManager.default.fileExists(atPath: initrd.path) else {
            throw QEMUEngineError.missingResource("The Linux kernel or initramfs is missing from the app bundle.")
        }

        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ).appendingPathComponent("PocketLinux", isDirectory: true)
        let sharedFolder = support.appendingPathComponent("Shared", isDirectory: true)
        let logsFolder = support.appendingPathComponent("Logs", isDirectory: true)
        try FileManager.default.createDirectory(at: sharedFolder, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: logsFolder, withIntermediateDirectories: true)

        // Keep Unix-domain socket paths short enough for sockaddr_un.sun_path.
        // Use NSTemporaryDirectory itself, matching the upstream launcher. iOS
        // gives the app a long sandbox path; adding a subdirectory would exceed
        // sockaddr_un.sun_path's 104-byte limit.
        let socketDir = FileManager.default.temporaryDirectory
        let longestSocketPath = socketDir.appendingPathComponent("hvc11.sock").path
        guard longestSocketPath.utf8.count < 104 else {
            throw QEMUEngineError.missingResource("This iPad's temporary directory path is too long for QEMU's Unix console sockets.")
        }
        let socketNames = ["monitor", "agent", "control", "serial", "management"] + (0..<12).map { "hvc\($0)" }
        for name in socketNames {
            let staleSocket = socketDir.appendingPathComponent("\(name).sock")
            let attributes = try? FileManager.default.attributesOfItem(atPath: staleSocket.path)
            if attributes?[.type] as? FileAttributeType == .typeSocket {
                try? FileManager.default.removeItem(at: staleSocket)
            }
        }
        let serialLog = logsFolder.appendingPathComponent("linux-serial.log")
        try? FileManager.default.removeItem(at: serialLog)

        let firmwareDirectory = resources.path
        let memoryValue = "\(min(max(profile.memoryMiB, 512), 2048))M"
        let vcpus = UInt32(min(max(profile.cpuCores, 1), 2))
        display.terminalText = "PocketLinux — starting the Linux virtual machine…\n"
        display.consoleConnected = false

        let connectedFD: Int32 = try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                qemuImage.path.withCString { qemu in
                    kernel.path.withCString { kernelPath in
                        initrd.path.withCString { initrdPath in
                            firmwareDirectory.withCString { firmware in
                                diskURL.path.withCString { disk in
                                    sharedFolder.path.withCString { share in
                                        memoryValue.withCString { memory in
                                            socketDir.path.withCString { sockets in
                                                serialLog.path.withCString { log in
                                                    pocketlinux_start_qemu(
                                                        qemu, kernelPath, initrdPath, firmware,
                                                        disk, share, memory, sockets, log, vcpus
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // QEMU starts on its own worker thread. Wait for its hvc0
                // listener, then attach the native terminal to the guest.
                let deadline = Date().addingTimeInterval(30)
                var fd: Int32 = -1
                while Date() < deadline {
                    fd = socketDir.path.withCString { pocketlinux_connect_console($0) }
                    if fd >= 0 { break }
                    usleep(200_000)
                }

                if fd < 0 {
                    socketDir.path.withCString { _ = pocketlinux_monitor_command($0, "quit") }
                    let logText = (try? String(contentsOf: serialLog, encoding: .utf8)) ?? ""
                    let logTail = String(logText.suffix(2400))
                    let detail = logTail.isEmpty ? "No serial output was captured." : "Serial output:\n\(logTail)"
                    continuation.resume(throwing: QEMUEngineError.consoleUnavailable(
                        "QEMU did not expose its Linux console within 30 seconds. \(detail)"
                    ))
                } else {
                    continuation.resume(returning: fd)
                }
            }
        }

        socketDirectory = socketDir
        consoleFileDescriptor = connectedFD
        isRunning = true
        display.consoleConnected = true
        display.append("Connected to Linux console hvc0.\n")
        beginConsoleRead(fileDescriptor: connectedFD)
    }

    func stop() async {
        guard let socketDirectory else {
            isRunning = false
            return
        }

        // Ask the guest to shut down cleanly first. If it does not exit, the
        // QEMU monitor receives quit as a bounded fallback.
        socketDirectory.path.withCString {
            _ = pocketlinux_monitor_command($0, "system_powerdown")
        }
        try? await Task.sleep(nanoseconds: 6_000_000_000)
        socketDirectory.path.withCString {
            _ = pocketlinux_monitor_command($0, "quit")
        }

        if consoleFileDescriptor >= 0 {
            pocketlinux_close_socket(consoleFileDescriptor)
            consoleFileDescriptor = -1
        }
        self.socketDirectory = nil
        isRunning = false
        display.consoleConnected = false
        display.append("\nPocketLinux stopped. The virtual disk is preserved.\n")
    }

    func send(_ key: GuestKey) {
        let sequence: String
        switch key {
        case .escape: sequence = "\u{001B}"
        case .tab: sequence = "\t"
        case .enter: sequence = "\r"
        case .controlC: sequence = "\u{0003}"
        case .controlD: sequence = "\u{0004}"
        case .controlZ: sequence = "\u{001A}"
        case .up: sequence = "\u{001B}[A"
        case .down: sequence = "\u{001B}[B"
        case .right: sequence = "\u{001B}[C"
        case .left: sequence = "\u{001B}[D"
        case .home: sequence = "\u{001B}[H"
        case .end: sequence = "\u{001B}[F"
        case .pageUp: sequence = "\u{001B}[5~"
        case .pageDown: sequence = "\u{001B}[6~"
        case .backspace: sequence = "\u{007F}"
        case .delete: sequence = "\u{001B}[3~"
        case .f1: sequence = "\u{001B}OP"
        case .f2: sequence = "\u{001B}OQ"
        case .f3: sequence = "\u{001B}OR"
        case .f4: sequence = "\u{001B}OS"
        case .f5: sequence = "\u{001B}[15~"
        case .f6: sequence = "\u{001B}[17~"
        case .f7: sequence = "\u{001B}[18~"
        case .f8: sequence = "\u{001B}[19~"
        case .f9: sequence = "\u{001B}[20~"
        case .f10: sequence = "\u{001B}[21~"
        case .f11: sequence = "\u{001B}[23~"
        case .f12: sequence = "\u{001B}[24~"
        }
        writeToConsole(sequence)
    }

    func sendText(_ text: String) {
        writeToConsole(text)
    }

    private func writeToConsole(_ text: String) {
        guard consoleFileDescriptor >= 0, !text.isEmpty else { return }
        text.withCString { _ = pocketlinux_console_write(consoleFileDescriptor, $0) }
    }

    private func beginConsoleRead(fileDescriptor: Int32) {
        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            var buffer = [CChar](repeating: 0, count: 4096)
            while true {
                let count = buffer.withUnsafeMutableBufferPointer { pointer in
                    pocketlinux_console_read(fileDescriptor, pointer.baseAddress, pointer.count)
                }
                guard count > 0 else { break }
                let bytes = buffer.prefix(count).map { UInt8(bitPattern: $0) }
                let chunk = String(decoding: bytes, as: UTF8.self)
                Task { @MainActor [weak self] in
                    self?.display.append(chunk)
                }
            }
            Task { @MainActor [weak self] in
                guard let self, self.consoleFileDescriptor == fileDescriptor else { return }
                self.display.consoleConnected = false
                self.display.append("\nThe Linux console disconnected.\n")
            }
        }
    }
}

private enum QEMUEngineError: LocalizedError {
    case missingResource(String)
    case consoleUnavailable(String)

    var errorDescription: String? {
        switch self {
        case .missingResource(let message), .consoleUnavailable(let message):
            return message
        }
    }
}
