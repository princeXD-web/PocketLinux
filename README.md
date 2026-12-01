# PocketLinux

PocketLinux launches its Linux virtual machine automatically when the app opens. It runs locally in the browser using [v86](https://github.com/copy/v86); it is not a cloud Linux session.

## Automatic internet behaviour

- The virtual network device is always attached to Linux.
- When the iPad has an internet connection, Linux can use the configured network relay.
- When the iPad has no internet connection, guest internet access is unavailable automatically.
- There is no Offline/Online switch or manual network mode.

The relay is a shared third-party service (`wss://relay.widgetry.org/`). It is not operated by PocketLinux; avoid sensitive accounts and private data over it.

## Offline launch

The first launch must be online so PocketLinux can download and cache its emulator runtime, WebAssembly CPU, BIOS files and Linux image. Later launches can boot using those cached files without internet. Browser storage can be cleared by iPadOS, so a cache eviction means downloading the files again.

The web app must be opened from an HTTPS website (or localhost) for service-worker offline support.

## Current limitations

- This is a browser-based x86 emulator, not a native iOS app and not ARM64 Linux.
- The included small Linux image is a demonstration image, not a full Ubuntu desktop.
- Guest filesystem persistence is not implemented yet.
- v86 does not emulate a 64-bit guest kernel or multiple CPU cores.
- Performance depends on the iPad and Safari. Keep the app in the foreground while Linux is running.
- The app has not yet been physically tested on an iPad.

## Run

Host this repository on GitHub Pages or another HTTPS static host, then open the URL in Safari. Linux starts automatically. Optionally use Safari's Add to Home Screen feature.
