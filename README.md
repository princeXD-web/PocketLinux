# PocketLinux for iPad

PocketLinux is a standalone iPad app. It is not a hosted website and does not require Safari or a browser tab.

## Download and install

1. Open the repository's **Releases** section.
2. Download **PocketLinux.ipa** from the release named **PocketLinux for iPad (latest)**.
3. Import the unsigned IPA into SideStore. SideStore signs it with your Apple development certificate when installing.

The release is replaced after every successful build from `main`, so it contains only the latest IPA. Older IPA releases are removed automatically.

The app targets iPadOS 15 or later. The IPA is unsigned; it is not an App Store-signed release.

## How Linux runs

- The app launches its Linux virtual machine automatically.
- The x86 Linux virtual machine runs locally on the iPad using the bundled v86 emulator runtime.
- The first launch needs an internet connection to download the emulator and Linux image. These assets are cached for later offline launches.
- Guest internet access uses the configured relay when the iPad is online. It is unavailable when the iPad is offline.

## Current technical limitations

- This is an x86 virtual machine running inside the iPad app, not a native ARM64 Linux kernel.
- The included Linux image is a small demonstration system, not a full Ubuntu desktop.
- Guest filesystem persistence is not implemented yet.
- Performance and available memory depend on the iPad model and iPadOS.
- Keep the app in the foreground while Linux is running.

## Build

GitHub Actions builds an unsigned iPad IPA on every push to `main`, then publishes it as the single current GitHub Release asset. The workflow also disables the obsolete GitHub Pages site and attempts to remove its old deployment entries.
