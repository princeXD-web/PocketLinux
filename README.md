# PocketLinux for iPad

PocketLinux is a native SwiftUI iPad application focused **only on Linux**. Windows and macOS guest support are intentionally out of scope. The app does not use HTML, CSS, JavaScript, Safari, or WKWebView.

## Build and install

GitHub Actions builds an unsigned iPad IPA from the `main` branch. Download the latest successful build from Actions and import the IPA into SideStore to sign and install it.

## Linux-only architecture

- Native SwiftUI iPad interface.
- Locally persisted Linux VM configuration.
- Linux guest display and keyboard abstractions.
- Intended QEMU system-emulation backend using the stock-iOS-compatible TCI interpreter path.

## Current implementation status

The app has been narrowed to Linux only. The Linux configuration and native interface are present, but **Linux does not boot yet**: QEMU-SE, the Linux boot-media pipeline, guest graphics, virtual storage, and keyboard input are not integrated. This build is not a working Linux emulator.

The next implementation milestone is integrating the iOS ARM64 TCI QEMU engine and connecting its lifecycle, display, storage, and input to the SwiftUI frontend. A successful CI IPA build alone does not prove Linux boots; that must also be tested on a physical iPad.
