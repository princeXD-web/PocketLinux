import SwiftUI

@main
struct PocketLinuxApp: App {
    @StateObject private var manager = VirtualMachineManager()

    var body: some Scene {
        WindowGroup {
            PocketLinuxRootView()
                .environmentObject(manager)
                .preferredColorScheme(.dark)
                .statusBarHidden(false)
        }
    }
}

struct PocketLinuxRootView: View {
    @EnvironmentObject private var manager: VirtualMachineManager
    @State private var selectedMachine: VirtualMachineProfile?
    @State private var showingManager = false

    var body: some View {
        NavigationView {
            ZStack {
                PocketPalette.background.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        header
                        hero
                        machineList
                        footer
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 18)
                    .padding(.bottom, 30)
                    .frame(maxWidth: 760)
                    .frame(maxWidth: .infinity)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingManager) {
                NativeVMManagerView()
                    .environmentObject(manager)
            }
            .sheet(item: $selectedMachine) { machine in
                NativeVMDetailView(machine: machine)
                    .environmentObject(manager)
            }
        }
        .navigationViewStyle(.stack)
    }

    private var header: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(PocketPalette.mint)
                    .frame(width: 42, height: 42)
                Image(systemName: "laptopcomputer")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(PocketPalette.ink)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("PocketLinux")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("POCKET EMULATOR")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.8)
                    .foregroundStyle(PocketPalette.muted)
            }
            Spacer()
            Button {
                showingManager = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(PocketPalette.panel, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(PocketPalette.stroke, lineWidth: 1))
            }
            .accessibilityLabel("Virtual machine manager")
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your computers.")
                .foregroundStyle(.white)
            + Text("\nOne iPad.")
                .foregroundStyle(PocketPalette.mint)
            Text("Choose an operating system. Your virtual machines stay on this iPad.")
                .font(.system(size: 14))
                .foregroundStyle(PocketPalette.muted)
                .lineSpacing(3)
        }
        .font(.system(size: 34, weight: .bold, design: .rounded))
        .tracking(-1.1)
        .padding(.top, 18)
    }

    private var machineList: some View {
        VStack(spacing: 12) {
            ForEach(GuestOperatingSystem.allCases) { os in
                let profile = manager.profile(for: os)
                Button {
                    selectedMachine = profile
                } label: {
                    NativeOSCard(os: os, profile: profile, state: manager.state(for: os))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Circle().fill(PocketPalette.mint).frame(width: 7, height: 7)
            Text("Native iPad interface")
            Spacer()
            Text("VM ENGINE SETUP IN PROGRESS")
                .tracking(0.8)
        }
        .font(.system(size: 9, weight: .semibold, design: .rounded))
        .foregroundStyle(PocketPalette.muted)
        .padding(.top, 4)
    }
}

private struct NativeOSCard: View {
    let os: GuestOperatingSystem
    let profile: VirtualMachineProfile
    let state: VirtualMachineState

    var body: some View {
        HStack(spacing: 15) {
            LaptopGlyph(os: os)
                .frame(width: 76, height: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text(os.vendor.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(os.tint)
                Text(os.title)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(os.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(PocketPalette.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 2)
            VStack(spacing: 5) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                Text("SETUP")
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .tracking(0.8)
            }
            .foregroundStyle(os.tint)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 14)
        .background(
            LinearGradient(colors: [PocketPalette.panel, PocketPalette.panel.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(PocketPalette.stroke, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct LaptopGlyph: View {
    let os: GuestOperatingSystem

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color(red: 0.08, green: 0.13, blue: 0.19))
                RoundedRectangle(cornerRadius: 5)
                    .stroke(Color.white.opacity(0.68), lineWidth: 2.5)
                Image(systemName: os.symbol)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(os.tint)
            }
            .frame(width: 61, height: 43)
            .padding(.horizontal, 6)
            Capsule().fill(LinearGradient(colors: [.gray, .white.opacity(0.9), .gray], startPoint: .leading, endPoint: .trailing))
                .frame(width: 74, height: 5)
        }
    }
}

private enum PocketPalette {
    static let background = Color(red: 0.035, green: 0.055, blue: 0.08)
    static let panel = Color(red: 0.075, green: 0.105, blue: 0.145)
    static let stroke = Color(red: 0.17, green: 0.23, blue: 0.30)
    static let muted = Color(red: 0.57, green: 0.64, blue: 0.72)
    static let mint = Color(red: 0.61, green: 0.91, blue: 0.75)
    static let ink = Color(red: 0.055, green: 0.12, blue: 0.085)
}
