import SwiftUI

struct NativeVMDetailView: View {
    @EnvironmentObject private var manager: VirtualMachineManager
    @Environment(\.dismiss) private var dismiss
    let machine: VirtualMachineProfile
    @State private var showingConfiguration = false
    @State private var commandLine = ""

    private var state: VirtualMachineState { manager.state(for: machine.operatingSystem) }

    var body: some View {
        NavigationView {
            ZStack {
                Color(red: 0.035, green: 0.055, blue: 0.08).ignoresSafeArea()
                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        Image(systemName: "terminal").font(.system(size: 27)).foregroundColor(machine.operatingSystem.tint)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(machine.name).font(.title2.bold()).foregroundColor(.white)
                            HStack(spacing: 6) {
                                Circle().fill(manager.display(for: machine.operatingSystem).consoleConnected ? Color.green : machine.operatingSystem.tint)
                                    .frame(width: 6, height: 6)
                                Text(manager.display(for: machine.operatingSystem).consoleConnected ? "LINUX CONSOLE CONNECTED" : state.label.uppercased())
                                    .font(.caption2.bold()).kerning(1.1).foregroundColor(machine.operatingSystem.tint)
                            }
                        }
                        Spacer()
                    }.padding(.top, 12)

                    NativeGuestDisplayView(display: manager.display(for: machine.operatingSystem))
                        .frame(maxWidth: .infinity)
                        .frame(height: 390)

                    if case .failed(let reason) = state {
                        Text(reason).font(.footnote).foregroundColor(.orange).multilineTextAlignment(.center)
                    }

                    HStack(spacing: 10) {
                        if state == .running || state == .preparing {
                            Button {
                                Task { await manager.stop(machine.operatingSystem) }
                            } label: {
                                Label("Stop Linux", systemImage: "stop.fill")
                                    .font(.headline).frame(maxWidth: .infinity).padding()
                                    .background(Color(red: 0.30, green: 0.12, blue: 0.13), in: RoundedRectangle(cornerRadius: 13))
                                    .foregroundColor(.white)
                            }
                            .disabled(state == .preparing)
                        } else {
                            Button {
                                Task { await manager.start(machine.operatingSystem) }
                            } label: {
                                Label(state == .preparing ? "Starting…" : "Start Linux", systemImage: "play.fill")
                                    .font(.headline).frame(maxWidth: .infinity).padding()
                                    .background(machine.operatingSystem.tint, in: RoundedRectangle(cornerRadius: 13))
                                    .foregroundColor(Color(red: 0.055, green: 0.12, blue: 0.085))
                            }
                            .disabled(state == .preparing)
                        }

                        Button { showingConfiguration = true } label: {
                            Image(systemName: "slider.horizontal.3").font(.headline)
                                .frame(width: 52, height: 52)
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 13))
                                .foregroundColor(.white)
                        }
                        .accessibilityLabel("Configure Linux virtual machine")
                    }

                    HStack(spacing: 7) {
                        TextField("Type a Linux command…", text: $commandLine)
                            .font(.system(.body, design: .monospaced))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .submitLabel(.send)
                            .onSubmit(sendCommand)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 11)
                            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundColor(.white)
                        Button(action: sendCommand) {
                            Image(systemName: "arrow.up.circle.fill").font(.system(size: 27))
                                .foregroundColor(machine.operatingSystem.tint)
                        }
                        .disabled(state != .running || commandLine.isEmpty)
                        .accessibilityLabel("Send command")
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach([GuestKey.escape, .tab, .controlC, .controlD, .up, .down, .left, .right, .backspace], id: \.self) { key in
                                Button(key.title) { manager.send(key) }
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .padding(.horizontal, 10).padding(.vertical, 8)
                                    .background(Color.white.opacity(0.08), in: Capsule())
                                    .foregroundColor(.white)
                                    .disabled(state != .running)
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        Label("\(manager.profile(for: machine.operatingSystem).memoryMiB) MB RAM", systemImage: "memorychip")
                        Label("\(manager.profile(for: machine.operatingSystem).cpuCores) vCPU", systemImage: "cpu")
                        Label("\(manager.profile(for: machine.operatingSystem).diskGiB) GB disk", systemImage: "internaldrive")
                    }.font(.caption2.weight(.medium)).foregroundColor(.secondary)
                    Spacer(minLength: 0)
                }.padding(18)
            }
            .navigationTitle("Linux VM").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { dismiss() }.foregroundColor(.white) } }
            .sheet(isPresented: $showingConfiguration) {
                NativeVMConfigurationView(profile: manager.profile(for: machine.operatingSystem)).environmentObject(manager)
            }
        }.navigationViewStyle(.stack)
    }

    private func sendCommand() {
        guard !commandLine.isEmpty else { return }
        manager.sendText(commandLine + "\r")
        commandLine = ""
    }
}

struct NativeGuestDisplayView: View {
    @ObservedObject var display: GuestDisplayModel

    var body: some View {
        ZStack {
            Color.black
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(display.terminalText.isEmpty ? "Linux terminal will appear here after the VM starts." : display.terminalText)
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .foregroundColor(Color(red: 0.63, green: 0.94, blue: 0.73))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                        Color.clear.frame(height: 1).id("terminal-bottom")
                    }.padding(12)
                }
                .onChange(of: display.terminalText) { _ in
                    proxy.scrollTo("terminal-bottom", anchor: .bottom)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.12), lineWidth: 1))
    }
}

struct NativeVMConfigurationView: View {
    @EnvironmentObject private var manager: VirtualMachineManager
    @Environment(\.dismiss) private var dismiss
    @State var profile: VirtualMachineProfile

    var body: some View {
        NavigationView {
            Form {
                Section("Machine") {
                    TextField("Name", text: $profile.name)
                    Stepper("Memory: \(profile.memoryMiB) MB", value: $profile.memoryMiB, in: 512...2048, step: 256)
                    Stepper("CPU cores: \(profile.cpuCores)", value: $profile.cpuCores, in: 1...2)
                    Stepper("Disk: \(profile.diskGiB) GB", value: $profile.diskGiB, in: 8...128, step: 4)
                }
                Section("Storage") {
                    Text("The Linux disk lives in PocketLinux's Application Support folder. It survives app restarts and is never silently shrunk.")
                        .font(.footnote).foregroundColor(.secondary)
                }
                Section("Emulation") {
                    Text("QEMU uses its TCTI interpreter backend. This works without JIT entitlement, but x86-64 Linux is software-emulated and can be slow on iPad.")
                        .font(.footnote).foregroundColor(.secondary)
                }
            }
            .navigationTitle("VM Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { manager.update(profile); dismiss() }
                }
            }
        }
    }
}

struct NativeVMManagerView: View {
    @EnvironmentObject private var manager: VirtualMachineManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section("Virtual machine") {
                    let profile = manager.profile(for: .linux)
                    HStack {
                        Image(systemName: "terminal").foregroundColor(GuestOperatingSystem.linux.tint)
                        VStack(alignment: .leading) {
                            Text("Linux")
                            Text("\(profile.memoryMiB) MB · \(profile.cpuCores) vCPU · \(profile.diskGiB) GB")
                                .font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
                Section("Runtime") {
                    Label("QEMU TCTI interpreter", systemImage: "cpu")
                    Text("The app launches the bundled QEMU framework in interpreter mode, so a JIT entitlement is not required.")
                        .font(.footnote).foregroundColor(.secondary)
                    Label("Virtio console with keyboard input", systemImage: "keyboard")
                    Text("The Linux console is connected through a local Unix-domain socket. Text commands and terminal control keys are sent directly to the guest.")
                        .font(.footnote).foregroundColor(.secondary)
                }
                Section("Persistent storage") {
                    Label("Linux disk stored locally", systemImage: "internaldrive")
                    Text("The raw disk image is retained in Application Support. Lowering the configured capacity never truncates an existing image.")
                        .font(.footnote).foregroundColor(.secondary)
                }
            }
            .navigationTitle("VM Manager")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
