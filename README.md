# PocketLinux for iPad

PocketLinux is a native SwiftUI iPad app for running an x86-64 Linux guest using the TCTI interpreter backend in the pinned QEMU fork. It does not use HTML, CSS, JavaScript, Safari, or WKWebView.

## Build and install

GitHub Actions builds an unsigned iPad IPA from `main`. Download the latest IPA from [GitHub Releases](https://github.com/princeXD-web/PocketLinux/releases/tag/latest) and import it into SideStore to sign and install it.

The CI workflow caches the compiled iOS QEMU dependencies so subsequent app changes do not need to rebuild the entire emulator toolchain from scratch.

## Implemented

- Native SwiftUI iPad interface, Linux VM settings, and a terminal view.
- Pinned iOS ARM64 QEMU framework using QEMU's TCTI interpreter backend; no JIT entitlement is required.
- Bundled x86-64 Linux kernel and Alpine-based initramfs from the pinned tctiSH guest.
- Native C bridge that starts QEMU in-process, creates its virtio console sockets, and sends monitor commands.
- Interactive hvc0 console with text input, Enter, common terminal control keys, arrows, and scrollback.
- Persistent sparse raw Linux disk in Application Support. Existing data is preserved and disk capacity is only expanded, never silently reduced.
- Shared host folder exposed to the guest through QEMU's 9p device.

## Important limitations and verification

The bundled upstream launcher explicitly uses `-display none`. The current frontend is therefore a real Linux **terminal VM**, not a graphical Linux desktop. A graphical framebuffer/display and pointer integration are not implemented.

The GitHub Actions build verifies that the native iPad app compiles and that the QEMU framework, kernel, and initramfs are packaged. It cannot prove that QEMU boots successfully on every physical iPad. First boot, console interaction, disk persistence after guest writes, and graceful shutdown still require testing on the target device. TCTI software emulation of x86-64 on iPad can be slow; the default guest allocation is deliberately conservative.

## Architecture and third-party code

- SwiftUI app and VM lifecycle manager.
- `pocketlinux_qemu_bridge.c`: small native bridge to the pinned TCTI QEMU launcher.
- QEMU and its iOS dependency frameworks are built from the pinned `tctiSH/qemu` and `tctiSH/tctiSH` submodules.
- Linux kernel and guest initramfs are supplied by the pinned tctiSH guest assets.

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for license notices. QEMU remains GPL-2.0-or-later; tctiSH components retain their upstream license.
