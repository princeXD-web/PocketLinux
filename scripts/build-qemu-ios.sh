#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UPSTREAM="$ROOT/third-party/tctish-build"
SYSROOT="$UPSTREAM/sysroot-iOS-arm64"
FRAMEWORKS="$SYSROOT/Frameworks"
APP="$ROOT/ios/PocketLinux"

if [[ ! -d "$UPSTREAM" ]]; then
  echo "Missing tctiSH build source submodule." >&2
  exit 1
fi

# Build the real iOS ARM64 QEMU framework and its dependencies.
make -C "$UPSTREAM" deps GUEST=prebuilt

QEMU_FRAMEWORK="$FRAMEWORKS/qemu-x86_64-softmmu.framework"
test -r "$QEMU_FRAMEWORK/qemu-x86_64-softmmu"
file "$QEMU_FRAMEWORK/qemu-x86_64-softmmu"
xcrun lipo -verify_arch arm64 "$QEMU_FRAMEWORK/qemu-x86_64-softmmu"
test -s "$UPSTREAM/assets/bzImage"
test -s "$UPSTREAM/assets/initrd.img"

mkdir -p "$APP/Resources/QEMU" "$APP/Resources/Linux"
find "$APP/Resources/QEMU" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
for framework in "$FRAMEWORKS"/*.framework; do
  [[ -d "$framework" ]] || continue
  cp -R "$framework" "$APP/Resources/QEMU/"
done

STAGED_QEMU="$APP/Resources/QEMU/qemu-x86_64-softmmu.framework/qemu-x86_64-softmmu"
test -r "$STAGED_QEMU"
xcrun lipo -verify_arch arm64 "$STAGED_QEMU"

cp "$UPSTREAM/assets/bzImage" "$APP/Resources/Linux/"
cp "$UPSTREAM/assets/initrd.img" "$APP/Resources/Linux/"
cp "$UPSTREAM/tctiSH/qemu_launcher.c" "$APP/QEMULauncher.c"
cp "$UPSTREAM/tctiSH/qemu_launcher.h" "$APP/qemu_launcher.h"

if [[ -d "$SYSROOT/share/qemu" ]]; then
  cp -R "$SYSROOT/share/qemu" "$APP/Resources/QEMU/firmware"
fi

echo "Staged iOS ARM64 QEMU, dependency frameworks, Linux kernel/initrd, firmware, and C launcher."
