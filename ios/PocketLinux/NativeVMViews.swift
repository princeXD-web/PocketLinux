import SwiftUI

struct NativeVMDetailView: View {
    @EnvironmentObject private var manager: VirtualMachineManager
    @Environment(\.dismiss) private var dismiss
    let machine: VirtualMachineProfile
    @State private var showingConfiguration = false
    private var state: VirtualMachineState { manager.state(for: machine.operatingSystem) }

    var body: some View {
        NavigationView {
            ZStack {
                Color(red: 0.035, green: 0.055, blue: 0.08).ignoresSafeArea()
                VStack(spacing: 18) {
                    HStack(spacing: 12) {
                        Image(systemName: machine.operatingSystem.symbol).font(.system(size: 28)).foregroundColor(machine.operatingSystem.tint)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(machine.name).font(.title2.bold()).foregroundColor(.white)
                            Text(state.label.uppercased()).font(.caption2.bold()).kerning(1.2).foregroundColor(machine.operatingSystem.tint)
                        }
                        Spacer()
                    }.padding(.top, 24)
                    NativeGuestDisplayView(display: nil).frame(maxWidth: .infinity).aspectRatio(4/3, contentMode: .fit)
                    Button {
                        Task { await manager.start(machine.operatingSystem) }
                    } label: {
                        Label(state == .preparing ? "Starting Linux…" : "Run Linux Desktop", systemImage: "play.fill")
                            .font(.headline).frame(maxWidth: .infinity).padding()
                            .background(machine.operatingSystem.tint, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundColor(Color(red: 0.055, green: 0.12, blue: 0.085))
                    }.disabled(state == .preparing || state == .running)
                    if case .failed(let reason) = state {
                        Text(reason).font(.footnote).foregroundColor(.orange).multilineTextAlignment(.center)
                    } else {
                        Text("Your Linux disk is stored locally and is kept when PocketLinux closes. The QEMU runtime must be linked before the guest can boot.")
                            .font(.footnote).multilineTextAlignment(.center).foregroundColor(.secondary)
                    }
                    HStack(spacing: 12) {
                        Label("\(machine.memoryMiB) MB RAM", systemImage: "memorychip")
                        Label("\(machine.cpuCores) CPU", systemImage: "cpu")
                        Label("\(machine.diskGiB) GB", systemImage: "internaldrive")
                    }.font(.caption.weight(.medium)).foregroundColor(.secondary).padding(.vertical, 12)
                    Button { showingConfiguration = true } label: {
                        Label("Configure machine", systemImage: "slider.horizontal.3")
                            .frame(maxWidth: .infinity).padding()
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    }.foregroundColor(.white)
                    Spacer(minLength: 10)
                }.padding(20)
            }
            .navigationTitle(machine.name).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { dismiss() }.foregroundColor(.white) } }
            .sheet(isPresented: $showingConfiguration) {
                NativeVMConfigurationView(profile: manager.profile(for: machine.operatingSystem)).environmentObject(manager)
            }
        }.navigationViewStyle(.stack)
    }
}

struct NativeGuestDisplayView: View {
    let display: GuestDisplayModel?
    var body: some View {
        ZStack {
            Color.black
            if let frame = display?.frame {
                Image(decorative: frame, scale: 1).resizable().interpolation(.none).aspectRatio(contentMode: .fit)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "display").font(.system(size: 36, weight: .light))
                    Text("GUEST DISPLAY").font(.system(size: 10, weight: .bold, design: .rounded)).kerning(1.8)
                }.foregroundColor(Color.white.opacity(0.42))
            }
        }.clipShape(RoundedRectangle(cornerRadius: 16))
         .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.12), lineWidth: 1))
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
                    Stepper("Memory: \(profile.memoryMiB) MB", value: $profile.memoryMiB, in: 512...8192, step: 512)
                    Stepper("CPU cores: \(profile.cpuCores)", value: $profile.cpuCores, in: 1...8)
                    Stepper("Disk: \(profile.diskGiB) GB", value: $profile.diskGiB, in: 8...128, step: 4)
                }
                Section {
                    Text("Settings save locally and are applied when a compatible VM engine is connected.")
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
                Section("Virtual machines") {
                    ForEach(GuestOperatingSystem.allCases) { os in
                        let profile = manager.profile(for: os)
                        HStack {
                            Image(systemName: os.symbol).foregroundColor(os.tint)
                            VStack(alignment: .leading) {
                                Text(profile.name)
                                Text("\(profile.memoryMiB) MB · \(profile.cpuCores) cores · \(profile.diskGiB) GB")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                }
                Section("Engine status") {
                    Label("Persistent Linux disk storage enabled", systemImage: "internaldrive")
                    Text("A sparse raw disk image is created in Application Support and retained across app launches. Existing disk contents are never shrunk or overwritten when settings change.")
                        .font(.footnote).foregroundColor(.secondary)
                    Label("QEMU runtime integration pending", systemImage: "cpu")
                    Text("The QEMU TCI runtime, Linux kernel/initrd boot configuration, display and input bridge are not connected yet, so the Run action reports the missing runtime rather than showing a fake desktop.")
                        .font(.footnote).foregroundColor(.secondary)
                }
            }
            .navigationTitle("VM Manager")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
