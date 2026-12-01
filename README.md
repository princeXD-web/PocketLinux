# PocketLinux for iPad

PocketLinux is a standalone iPad app. It is not a hosted website and does not require Safari or a browser tab.

## Download and install

1. Open the repository's **Releases** section.
2. Download **PocketLinux.ipa** from the release named **PocketLinux for iPad (latest)**.
3. Import the unsigned IPA into SideStore. SideStore signs it with your Apple development certificate when installing.

The release is replaced after every successful build from `main`, so it contains only the latest IPA. The IPA is designed to remain below 20 MB; the larger Linux operating-system image is downloaded separately on first launch.

## Linux desktop

PocketLinux uses the v86 x86 emulator and the official SliTaz Core i486 live ISO. SliTaz Core is a lightweight 32-bit Linux distribution with a GTK3 graphical desktop, system tools and an installer. The official image is approximately 55 MB.

- The app downloads the ISO directly from the SliTaz project mirror through its native iOS resource handler.
- The ISO is stored in the app's Application Support directory, so later launches can use it offline.
- The guest is configured with 256 MB RAM to meet the SliTaz Core live desktop's memory requirements.
- First launch needs an internet connection and enough free storage for the ISO.
- Guest internet access uses the configured v86 relay when the iPad is online.
- The Linux desktop is x86 emulation, not a native ARM64 Linux kernel.

## Current limitations

- The i486 desktop ISO is lightweight, but applications inside the virtual machine may run slowly because x86 is being emulated on iPad.
- Guest filesystem persistence beyond the downloaded live ISO is not implemented yet.
- The Linux desktop boot and interactive input still require validation on a physical iPad.
- Keep the app in the foreground while the virtual machine is running.

## Build

GitHub Actions builds an unsigned iPad IPA on every push to `main`, checks that the IPA is at most 20 MB, and publishes it as the single current GitHub Release asset. The operating-system ISO is not bundled into the IPA.
