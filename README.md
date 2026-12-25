# Kestrel OS 3.1

Kestrel OS is a pretend operating system for iPad and iPhone, with a Liquid Glass
desktop, lock screen, Control Center and built-in apps. It can also install and run
**real .ipa apps** inside it: its **Apps** icon opens a real app desktop.

## Credits

- **[zContainer](https://github.com/Jonny-Zhou/zContainer)** by **Jonny ([@Jonny-Zhou](https://github.com/Jonny-Zhou))**
  is the app desktop inside Apps (icons, folders, wallpapers, sources, app launching).
  Its desktop design comes from **Zeus's zContainer** ([getzeusapp/LiveContainer](https://github.com/getzeusapp/LiveContainer)).
  This repository is zContainer's source (version 2.0.0.123, commit
  `75620681acfc59aba0f5df3e3d40ee9d00eaaf45` on its `zcontainer` branch) with the
  Kestrel OS desktop added on top. See `ZCONTAINER-README.md`.
- **[LiveContainer](https://github.com/LiveContainer/LiveContainer)**, created by
  **Duy Tran Khanh ([@khanhduytran0](https://github.com/khanhduytran0))**, with its SwiftUI
  interface by **[@hugeBlack](https://github.com/hugeBlack)** and work from many contributors,
  is the engine zContainer is built on. See `LIVECONTAINER-README.md`.
- zContainer also includes SideStore support code (SideStore team), OpenSSL (Apache 2.0),
  CydiaSubstrate from ElleKit (BSD), zsign by zhlynn, StikJIT (MPL 2.0) and litehook (MIT).

The Credits app inside Kestrel OS lists all of this too. Huge thanks to everyone above.

## License

zContainer and LiveContainer are licensed under the **GNU Affero General Public
License v3.0** (see `LICENSE`). Kestrel OS is a modified version of zContainer, so
the whole project is distributed under the same license, with no warranty.

Changes from zContainer (Dec 25 2026):

- Added `LiveContainerSwiftUI/Kestrel/` (Kestrel OS desktop and apps, `KestrelHost.swift`, Credits app).
- `LiveContainerSwiftUI/App/LiveContainerSwiftUIApp.swift`: the main window shows Kestrel OS on top of zContainer's desktop.
- `LiveContainerSwiftUI/Home/Routing/HomeRouting.swift`: opening a link brings zContainer's desktop to the front.
- `LiveContainerSwiftUI/Home/HomeButton/HostHomeButtonController.swift`: the floating Home button hides while the Kestrel desktop is in front.
- `LiveContainer/Info.plist`: display name "Kestrel OS", URL scheme `kestrelos` (so it doesn't take zContainer's links).
- `xcconfigs/Global.xcconfig`: bundle ID `com.kestrelos.app`, so it never replaces an installed zContainer. `Resources/Assets.xcassets/ZCAppIcon.appiconset`: Kestrel OS icon.
- `LiveContainer.xcodeproj`: `ZCJITSpawner.m` and the task switcher files added to their targets so the Xcode build links; the Kestrel code is marked for iOS 26 (Liquid Glass).
- The pinned ZCJIT sources are fetched during the build from Jonny-Zhou/LCTweaks, as zContainer's own build does.
- `.github/workflows/`: one workflow that builds `KestrelOS.ipa` and posts it to Releases; zContainer's own release workflows were removed.

## Build

Every push to `main` builds `KestrelOS.ipa` on GitHub Actions and posts it on the
Releases page. The Kestrel desktop needs iPadOS/iOS 26; on older systems you get zContainer's desktop.

Install Kestrel OS directly with SideStore. It can't run inside zContainer or LiveContainer, since it is a container app itself.
