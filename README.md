# PocketLinux for iPad

PocketLinux is a native SwiftUI iPad application focused **only on Linux**. Windows and macOS guest support are intentionally out of scope. The app does not use HTML, CSS, JavaScript, Safari, or WKWebView.

## Build and install

GitHub Actions builds an unsigned iPad IPA from the `main` branch. Download the latest successful build from Actions and import the IPA into SideStore to sign and install it.

## Linux-only architecture

- Native SwiftUI iPad interface.
- Locally persisted Linux VM configuration.
- Linux guest display and keyboard abstractions.
- Upstream QEMU system-emulation backend using QEMU's TCG TCI interpreter path for stock iOS (no JIT).

## Current implementation status

The app has been narrowed to Linux only. Native configuration and durable disk provisioning are implemented. On first Run, PocketLinux creates a sparse raw disk image in Application Support; subsequent launches reuse the same image. The image is only grown, never silently truncated, so guest files survive app relaunches. **Linux still does not boot yet**: the QEMU iOS runtime, Linux kernel/initrd boot path, guest graphics and keyboard bridge are not integrated. This build is not yet a working Linux emulator.

The Run Linux Desktop action now prepares/reuses the persistent guest disk and reports the missing runtime honestly. The next milestone is compiling the pinned TCTI QEMU fork and its dependencies for iOS ARM64, then linking its in-process launcher and connecting lifecycle, display, storage, keyboard input and snapshot-based resume. A successful CI IPA build alone does not prove Linux boots; that must also be tested on a physical iPad.
