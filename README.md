# PocketLinux

PocketLinux is an early, browser-based Linux emulator project designed for iPad. It runs a small x86 Linux guest locally in the browser using [v86](https://github.com/copy/v86). It does not connect to a cloud Linux machine.

## Current prototype

- Installable web app (PWA) for HTTPS hosting.
- Responsive iPad-friendly interface.
- Local x86 emulation using v86 and WebAssembly.
- Offline preparation downloads and caches the emulator runtime, WebAssembly module, BIOS files and Linux boot image.
- Offline mode starts the guest without a virtual network device.
- Online mode attaches a virtual NE2000 network card through the public v86 community relay at `wss://relay.widgetry.org/`.
- A simple on-screen text-entry panel sends commands to the guest keyboard.
- No account, cloud VM, paid service or backend is required by this prototype.

## Run it

Serve the repository root over HTTPS (or localhost). For example, use GitHub Pages or another static host.

1. Open the hosted site in Safari on iPad.
2. While connected to Wi-Fi, choose **Prepare for offline** and wait until all five resources are cached.
3. Optionally use Safari's **Add to Home Screen** action to install the web app.
4. Choose Offline or Online before starting Linux.
5. Tap **Start Linux**.

After the first successful preparation, the app shell and emulator assets can be used offline. iPadOS may evict website storage under storage pressure; if that happens, reconnect and prepare offline again.

## Online mode and privacy

Online mode gives the emulated guest a virtual network device through a shared community relay. The relay is operated by a third party, not by PocketLinux. Do not use it for passwords, private accounts, sensitive files or confidential activity. Offline mode omits the guest network device entirely.

The app itself still needs to be served from HTTPS for service workers and installability. The first asset download also requires internet access.

## Important limitations

- This is **not** a native iOS app and does not replace iPadOS.
- v86 emulates an x86 PC; it is not native ARM64 Linux and does not use the iPad's hardware virtualization.
- The current boot image is a small Linux demonstration image, not Ubuntu, Debian XFCE or a full modern desktop.
- v86 currently does not support 64-bit guest kernels and has no multicore emulation. Expect modest performance on an iPad 9.
- The current live demo image may not preserve guest filesystem changes after a fresh boot. Persistent virtual disks and reliable session snapshots are future work.
- iOS Safari can suspend background tabs and can clear cached site data. Keep the PocketLinux tab active while Linux is running.

## Development status

This repository contains the first PWA prototype. It has not yet been validated on a physical iPad. The online guest network requires the external relay to be reachable and supported by the guest image.

See [third-party notices](./THIRD_PARTY_NOTICES.md) for upstream component information.
