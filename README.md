# PocketLinux

PocketLinux launches its Linux virtual machine automatically when the app opens. It runs locally in a browser view using [v86](https://github.com/copy/v86); it is not a cloud Linux session.

## iPad IPA build

Every push to `main` and every manual workflow run builds an iPad IPA using GitHub Actions. Open the repository's **Actions** tab, select **Build PocketLinux IPA**, open the successful run, and download the `PocketLinux-iPad-IPA` artifact. Import that IPA into SideStore; SideStore signs it with your Apple development certificate when installing.

The generated IPA is an unsigned build artifact, not an App Store-signed release. The app targets iPadOS 15 or later.

## Automatic internet behaviour

- The virtual network device is always attached to Linux.
- When the iPad has an internet connection, Linux can use the configured network relay.
- When the iPad has no internet connection, guest internet access is unavailable automatically.
- There is no Offline/Online switch or manual network mode.

The relay is a shared third-party service (`wss://relay.widgetry.org/`). It is not operated by PocketLinux; avoid sensitive accounts and private data over it.

## Offline launch

The first launch must be online so PocketLinux can download and cache its emulator runtime, WebAssembly CPU, BIOS files and Linux image. Later launches can boot using saved app storage without internet. iPadOS can clear app data if the app is removed or storage is reclaimed.

## Current limitations

- This is a browser-based x86 emulator, not native ARM64 Linux.
- The included small Linux image is a demonstration image, not a full Ubuntu desktop.
- Guest filesystem persistence is not implemented yet.
- v86 does not emulate a 64-bit guest kernel or multiple CPU cores.
- Performance depends on the iPad. Keep PocketLinux in the foreground while Linux is running.
- The IPA is built automatically by GitHub Actions; it has not yet been physically tested on an iPad.

## GitHub Pages website

The repository includes an automatic GitHub Pages deployment workflow. In the repository, open **Settings → Pages** and set **Build and deployment → Source** to **GitHub Actions**. After that, every push to `main` publishes the website automatically.

Website URL: https://princexd-web.github.io/PocketLinux/

Open the URL in Safari. Linux starts automatically. The web version also supports Add to Home Screen. The first launch must be online to download the emulator and Linux image; later launches can use the saved files offline.
