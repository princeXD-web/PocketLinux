import Foundation
import SwiftUI

enum GuestOperatingSystem: String, CaseIterable, Identifiable, Codable {
    case linux
    var id: String { rawValue }
    var title: String {
        return "Linux"
    }
    var vendor: String {
        return "Open source"
    }
    var subtitle: String {
        return "Linux virtual computer"
    }
    var symbol: String {
        return "terminal"
    }
    var tint: Color {
        return Color(red: 0.61, green: 0.91, blue: 0.75)
    }
}

struct VirtualMachineProfile: Identifiable, Codable, Equatable {
    var id: String
    var operatingSystem: GuestOperatingSystem
    var name: String
    var memoryMiB: Int
    var cpuCores: Int
    var diskGiB: Int
    var imageBookmark: Data?
    static func standard(for os: GuestOperatingSystem) -> VirtualMachineProfile {
        VirtualMachineProfile(id: os.rawValue, operatingSystem: os, name: os.title,
                              memoryMiB: 1024, cpuCores: 1,
                              diskGiB: 16, imageBookmark: nil)
    }
}

enum VirtualMachineState: Equatable {
    case stopped, preparing, running, paused
    case failed(String)
    var label: String {
        switch self {
        case .stopped: return "Stopped"
        case .preparing: return "Preparing"
        case .running: return "Running"
        case .paused: return "Paused"
        case .failed: return "Needs setup"
        }
    }
}

enum GuestKey: String, CaseIterable, Identifiable {
    case escape, tab, enter, controlC, controlD, controlZ
    case up, down, left, right, home, end, pageUp, pageDown, backspace, delete
    case f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12
    var id: String { rawValue }
    var title: String {
        switch self {
        case .escape: return "Esc"; case .tab: return "Tab"; case .enter: return "Enter"
        case .controlC: return "Ctrl+C"; case .controlD: return "Ctrl+D"; case .controlZ: return "Ctrl+Z"
        case .up: return "↑"; case .down: return "↓"; case .left: return "←"; case .right: return "→"
        case .home: return "Home"; case .end: return "End"; case .pageUp: return "PgUp"; case .pageDown: return "PgDn"
        case .backspace: return "⌫"; case .delete: return "Del"
        default: return rawValue.uppercased()
        }
    }
}

@MainActor
final class GuestDisplayModel: ObservableObject {
    @Published var frame: CGImage?
    @Published var resolution = CGSize(width: 1024, height: 768)
    @Published var hasKeyboardFocus = false
    @Published var terminalText = ""
    @Published var consoleConnected = false

    func append(_ text: String) {
        terminalText.append(text)
        if terminalText.count > 80000 {
            terminalText = String(terminalText.suffix(60000))
        }
    }
}

/// Native frontend/backend contract. QEMU-SE will implement this protocol.
@MainActor
protocol VirtualMachineEngine: AnyObject {
    var display: GuestDisplayModel { get }
    func start(profile: VirtualMachineProfile, diskURL: URL) async throws
    func stop() async
    func send(_ key: GuestKey)
    func sendText(_ text: String)
}

@MainActor
final class VirtualMachineManager: ObservableObject {
    @Published private(set) var profiles: [VirtualMachineProfile] = []
    @Published private(set) var states: [GuestOperatingSystem: VirtualMachineState] = [:]
    @Published private(set) var activeOS: GuestOperatingSystem?
    @Published var lastError: String?
    private let storageKey = "PocketLinux.native.vmProfiles.v1"
    private var engines: [GuestOperatingSystem: VirtualMachineEngine] = [:]
    private let diskStore = PersistentDiskStore()

    init() {
        engines[.linux] = QEMUVirtualMachineEngine()
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([VirtualMachineProfile].self, from: data) {
            profiles = saved
        } else {
            profiles = GuestOperatingSystem.allCases.map(VirtualMachineProfile.standard)
            persist()
        }
        GuestOperatingSystem.allCases.forEach { states[$0] = .stopped }
    }

    func profile(for os: GuestOperatingSystem) -> VirtualMachineProfile {
        profiles.first(where: { $0.operatingSystem == os }) ?? .standard(for: os)
    }
    func state(for os: GuestOperatingSystem) -> VirtualMachineState { states[os] ?? .stopped }
    func display(for os: GuestOperatingSystem) -> GuestDisplayModel {
        engines[os]?.display ?? GuestDisplayModel()
    }
    func update(_ profile: VirtualMachineProfile) {
        guard let index = profiles.firstIndex(where: { $0.operatingSystem == profile.operatingSystem }) else { return }
        profiles[index] = profile
        persist()
    }
    func diskURL(for os: GuestOperatingSystem) throws -> URL {
        try diskStore.prepareDisk(for: profile(for: os))
    }

    func start(_ os: GuestOperatingSystem) async {
        states[os] = .preparing
        activeOS = os
        do {
            let disk = try diskURL(for: os)
            guard let engine = engines[os] else {
                states[os] = .failed("QEMU runtime is not linked into this build. Your persistent disk has been created and retained.")
                lastError = "The Linux disk is stored at \(disk.lastPathComponent), but the QEMU runtime is not linked yet."
                activeOS = nil
                return
            }
            try await engine.start(profile: profile(for: os), diskURL: disk)
            states[os] = .running
        } catch {
            states[os] = .failed(error.localizedDescription)
            lastError = error.localizedDescription
            activeOS = nil
        }
    }
    func stop(_ os: GuestOperatingSystem) async {
        await engines[os]?.stop()
        states[os] = .stopped
        if activeOS == os { activeOS = nil }
    }
    func send(_ key: GuestKey) {
        guard let os = activeOS else { return }
        engines[os]?.send(key)
    }
    func sendText(_ text: String) {
        guard let os = activeOS else { return }
        engines[os]?.sendText(text)
    }
    private func persist() {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}

/// Owns the guest's durable virtual disk inside Application Support.
/// The raw image is sparse: its logical capacity is the configured disk size,
/// while APFS allocates physical blocks only as the guest writes them.
struct PersistentDiskStore {
    private let fileManager = FileManager.default

    func prepareDisk(for profile: VirtualMachineProfile) throws -> URL {
        let root = try fileManager.url(for: .applicationSupportDirectory,
                                       in: .userDomainMask, appropriateFor: nil,
                                       create: true)
            .appendingPathComponent("PocketLinux/VMs/\(profile.operatingSystem.rawValue)",
                                    isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        let image = root.appendingPathComponent("system.raw")
        let requestedBytes = UInt64(profile.diskGiB) * 1_073_741_824

        if !fileManager.fileExists(atPath: image.path) {
            guard fileManager.createFile(atPath: image.path, contents: nil) else {
                throw DiskStoreError.cannotCreateImage
            }
        }

        let handle = try FileHandle(forWritingTo: image)
        defer { try? handle.close() }
        let currentBytes = try handle.seekToEnd()
        // Never truncate an existing guest disk when the user lowers the setting.
        // Growing is safe; shrinking could irreversibly destroy guest filesystems.
        if currentBytes < requestedBytes {
            try handle.truncate(atOffset: requestedBytes)
            try handle.synchronize()
        }
        return image
    }
}

enum VMManagerError: LocalizedError {
    case engineUnavailable
    var errorDescription: String? { "The Linux virtual machine engine is unavailable in this build." }
}

enum DiskStoreError: LocalizedError {
    case cannotCreateImage
    var errorDescription: String? {
        "PocketLinux could not create the persistent Linux disk image. Check available iPad storage."
    }
}
