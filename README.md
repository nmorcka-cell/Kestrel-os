# Kestrel OS 3.0

Kestrel OS is a pretend operating system for iPad and iPhone, with a Liquid Glass
desktop, lock screen, Control Center and built-in apps. Version 3.0 can also
install and run **real .ipa apps** inside it, through its **Apps** icon.

## Credits: LiveContainer

The part of Kestrel OS that runs real apps is
**[LiveContainer](https://github.com/LiveContainer/LiveContainer)**, created by
**Duy Tran Khanh ([@khanhduytran0](https://github.com/khanhduytran0))**, with its
SwiftUI interface by **[@hugeBlack](https://github.com/hugeBlack)** and work from
many other contributors (see `LIVECONTAINER-README.md` and the Credits app inside
Kestrel OS). This repository is LiveContainer's source code
(version 3.8.16, upstream commit `8db91242de6e8aba139bbb97dcd897dc7ea6294b`, Dec 19 2026)
with the Kestrel OS desktop added on top. Huge thanks to the LiveContainer team.

## License

LiveContainer is licensed under the **GNU Affero General Public License v3.0**
(see `LICENSE`). Kestrel OS is a modified version of LiveContainer, so the whole
project is distributed under the same license.

Changes from upstream LiveContainer (Dec 25 2026):

- Added `LiveContainerSwiftUI/Kestrel/` (the Kestrel OS desktop and apps, `KestrelHost.swift`, Credits app).
- `LiveContainerSwiftUI/App/LiveContainerSwiftUIApp.swift`: the main window shows Kestrel OS on top of LiveContainer's interface.
- `LiveContainer/Info.plist`: display name "Kestrel OS".
- `Resources/Assets.xcassets/AppIcon.appiconset`: Kestrel OS icon.
- `LiveContainer.xcodeproj`: LiveContainerSwiftUI framework targets iOS 26.0 (needed for Liquid Glass).
- `.github/workflows/build.yml`: builds `KestrelOS.ipa` and posts it to Releases. LiveContainer's own release workflows were removed.

## Build

Every push to `main` builds `KestrelOS.ipa` on GitHub Actions and posts it on the
Releases page. Requires iPadOS/iOS 26.

## Setup on the device

1. Install `KestrelOS.ipa` with SideStore (keep the app extensions if SideStore asks).
2. Open Kestrel OS, unlock, tap **Apps**.
3. In Apps, open **Settings** and tap **Import Certificate from AltStore/SideStore**, then **Export** in SideStore.
4. Run **JIT-Less Mode Diagnose → Test JIT-Less Mode**. It should pass.
5. Tap **+** in the Apps tab, pick an .ipa from Files, then tap the app to run it.

Tap the glass **Kestrel OS** button to go back to the desktop.
