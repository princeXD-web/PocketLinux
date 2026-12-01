#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UPSTREAM="$ROOT/third-party/tctish-build"
SYSROOT="$UPSTREAM/sysroot-iOS-arm64"
FRAMEWORK="$SYSROOT/Frameworks/qemu-x86_64-softmmu.framework"
APP="$ROOT/ios/PocketLinux"

if [[ ! -d "$UPSTREAM" ]]; then
  echo "Missing tctiSH build source submodule." >&2
  exit 1
fi

# Build the real iOS ARM64 QEMU framework using the upstream TCTI build.
# GUEST=prebuilt avoids rebuilding its Linux kernel/rootfs in CI.
make -C "$UPSTREAM" deps GUEST=prebuilt

test -x "$FRAMEWORK/qemu-x86_64-softmmu" || test -f "$FRAMEWORK/qemu-x86_64-softmmu"
test -s "$UPSTREAM/assets/bzImage"
test -s "$UPSTREAM/assets/initrd.img"

mkdir -p "$APP/Resources/QEMU" "$APP/Resources/Linux"
rm -rf "$APP/Resources/QEMU/qemu-x86_64-softmmu.framework"
cp -R "$FRAMEWORK" "$APP/Resources/QEMU/"
cp "$UPSTREAM/assets/bzImage" "$APP/Resources/Linux/"
cp "$UPSTREAM/assets/initrd.img" "$APP/Resources/Linux/"
cp "$UPSTREAM/tctiSH/qemu_launcher.c" "$APP/QEMULauncher.c"
cp "$UPSTREAM/tctiSH/qemu_launcher.h" "$APP/QEMULauncher.h"

# Include the firmware directory QEMU expects at runtime.
if [[ -d "$SYSROOT/share/qemu" ]]; then
  rm -rf "$APP/Resources/QEMU/firmware"
  cp -R "$SYSROOT/share/qemu" "$APP/Resources/QEMU/firmware"
fi

echo "Built and staged iOS ARM64 QEMU, Linux kernel/initrd, and native launcher bridge."
