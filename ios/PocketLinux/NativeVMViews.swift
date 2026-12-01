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
                        Image(systemName: machine.operatingSystem.symbol).font(.system(size: 28)).foregroundStyle(machine.operatingSystem.tint)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(machine.name).font(.title2.bold()).foregroundStyle(.white)
                            Text(state.label.uppercased()).font(.caption2.bold()).tracking(1.2).foregroundStyle(machine.operatingSystem.tint)
                        }
                        Spacer()
                    }.padding(.top, 24)
                    NativeGuestDisplayView(display: nil).frame(maxWidth: .infinity).aspectRatio(4/3, contentMode: .fit)
                    Text("Native VM engine not connected").font(.headline).foregroundStyle(.white)
                    Text("The native interface and VM management layer are in place. The QEMU engine and guest display adapter must be integrated before this machine can boot.")
                        .font(.subheadline).multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal, 16)
                    HStack(spacing: 12) {
                        Label("\(machine.memoryMiB) MB RAM", systemImage: "memorychip")
                        Label("\(machine.cpuCores) CPU", systemImage: "cpu")
                        Label("\(machine.diskGiB) GB", systemImage: "internaldrive")
                    }.font(.caption.weight(.medium)).foregroundStyle(.secondary).padding(.vertical, 12)
                    Button { showingConfiguration = true } label: {
                        Label("Configure machine", systemImage: "slider.horizontal.3")
                            .frame(maxWidth: .infinity).padding()
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    }.foregroundStyle(.white)
                    Spacer(minLength: 10)
                }.padding(20)
            }
            .navigationTitle(machine.name).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { dismiss() }.foregroundStyle(.white) } }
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
                    Text("GUEST DISPLAY").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(1.8)
                }.foregroundStyle(Color.white.opacity(0.42))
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
                        .font(.footnote).foregroundStyle(.secondary)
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
                            Image(systemName: os.symbol).foregroundStyle(os.tint)
                            VStack(alignment: .leading) {
                                Text(profile.name)
                                Text("\(profile.memoryMiB) MB · \(profile.cpuCores) cores · \(profile.diskGiB) GB")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Engine status") {
                    Label("Native QEMU integration pending", systemImage: "cpu")
                    Text("UTM's iOS build requires native QEMU/SPICE sysroots. Its SE edition uses a threaded interpreter for stock iOS without JIT.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("VM Manager")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
