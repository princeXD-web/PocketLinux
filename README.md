# PocketLinux for iPad

PocketLinux is being rebuilt as a native SwiftUI iPad application. The app interface is Swift; it does not use a website, Safari, HTML, CSS, JavaScript, or WKWebView.

## Build and install

GitHub Actions builds an unsigned iPad IPA from the `main` branch. Download the latest successful build artifact from Actions, extract the ZIP, and import the IPA into SideStore to sign and install it.

## Native architecture

- SwiftUI iPad application and native controls.
- Persistent virtual-machine profiles stored locally.
- VM lifecycle and guest-display interfaces designed for a QEMU-based backend.
- Native guest keyboard input abstraction.

## Current implementation status

The native app shell, VM profile manager, settings, and guest display placeholder are implemented. The QEMU/UTM-SE engine, guest graphics, storage, and input backends are **not integrated yet**, so guest operating systems do not boot in this build. The app must not be represented as a working Linux VM until that backend is added and tested on a physical iPad.

## Emulator engine

The intended engine is based on UTM's iOS architecture and QEMU. Standard iOS does not provide unrestricted JIT to ordinary sideloaded apps; the stock-device-compatible UTM SE threaded-interpreter approach is the relevant route. Integrating it requires the correct iOS ARM64 TCI sysroots, native dependencies, and packaging workflow.
