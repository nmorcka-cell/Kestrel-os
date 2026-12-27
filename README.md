# Kestrel OS 5.0

> **AI agents and new contributors:** start with [docs/HANDOVER.md](docs/HANDOVER.md). It
> explains what has been built (4.0 to 5.0), how the build and release work, where the code
> is, what can't work inside an app, and the credits that must stay. The full numbered
> feature list is in [docs/CHANGELOG.md](docs/CHANGELOG.md).

Current release: **Kestrel OS 5.4**, 440 features.

Kestrel OS is an iPad and iPhone app with its own original design that feels like
iOS 26 and iPadOS 26: Liquid Glass, a lock screen, Notification Center, Control
Center, Focus, Spotlight, windows with a menu bar, and a set of Kestrel apps. It also
installs and runs **real .ipa apps** inside it.

Since 4.0 the app desktop is Kestrel OS's real home
screen. Your installed apps and Kestrel's own apps (Perch, Settings, Files, Photos,
Camera, Music, Glide, Notes, Reminders, Calendar, Clock, Weather, Calculator, Maps,
Translate, Kestrel Assist, Image Studio, Journal, Voice Memos, Preview, Credits) share
it, with folders, jiggle editing, the dock and Kestrel widgets (tap **Edit**, then
**Add Kestrel Widget**). See [docs/iOS26-FEATURES.md](docs/iOS26-FEATURES.md) for every
iOS 26 feature and what an app can and can't do.

- **Notification Center:** swipe down from the top left corner.
- **Control Center:** swipe down from the top right corner. Tap Edit Controls to change it.
- **Lock screen:** press and hold the clock to customize it.
- **Windows (iPad):** drag the title bar to move, the corner to resize, flick to an edge
  to tile, up for full screen, down to minimize. Hold the green button for tiling.

- **Home menu:** choose zContainer's, Kestrel's own or LiveContainer's list in Settings > Home Screen.
- **Lock:** a passcode, a doodle, a pattern or Face ID for Kestrel itself, in Settings > Lock Screen.

## Terminal

**Terminal** is a real Alpine Linux shell, emulated with [iSH](https://github.com/ish-app/ish). Install
software with `apk add`, and find your Kestrel Files at `/mnt/kestrel`. It isn't a jailbreak: it can't touch
iPadOS or other apps, and it's slower than a computer, because apps can't make machine code. The engine's source
and build script are in [`Linux/`](Linux).

## Signing certificate

Kestrel OS signs the apps you add with a .p12 certificate. **Any certificate works**,
as long as it's from the same team that signed Kestrel OS (an
iOS rule: apps signed by another team won't open). If SideStore installed Kestrel OS:
open SideStore, go to **Settings > Export Signing Certificate**, save the .p12 with a
password, then in Kestrel open **Kestrel Sign > Certificates** and tap **Add a Certificate**.

## Perch tweak store

**Perch** is a tweak store in the spirit of Sileo. It reads normal Cydia/Sileo (APT)
repos, lets you browse and search their packages, adds **jailbreak apps** (packages with
an `.app` in `Applications`) to Kestrel, and installs
**app tweaks** into the apps you run in Kestrel, using LiveContainer's built-in TweakLoader.
Jailbreak apps that need root or system files may not open or may only partly work.

- **Sources:** tap + and type a repo address. No repo is added until you add it.
- **Get:** Perch downloads the .deb, finds the tweak libraries in it
  (`Library/MobileSubstrate/DynamicLibraries`, `Library/TweakInject`, rootful or rootless),
  checks they can load (arm64 code, no missing jailbreak libraries), and asks which apps
  get it: single apps or **All apps**.
- **Where files go:** an app's tweaks go in its own tweak folder inside `Tweaks`
  (Perch makes one named "<App> Tweaks" and sets it in the app's settings if it has none).
  **All apps** puts them in the root of `Tweaks`. Remove them in Perch's **Installed** tab.
- **Terminal:** Perch has a Terminal tab with built-in commands: `apt update`, `apt search`,
  `apt install <package> [--all | --app <id>]`, `apt remove`, `apt add-repo`, `apt apps`, and
  file commands (`ls`, `cd`, `cat`, `cp`, `mv`, `rm`, `mkdir`) inside Kestrel's own storage.
  Any other command runs in Kestrel OS's Linux. Type `help`.
- **Not supported:** tweaks for SpringBoard, the Lock Screen, Control Center, system
  daemons or Apple's own apps, themes, and anything else that needs a jailbroken device.
  Paid packages can't be bought or installed. Settings panes for the jailbreak Settings app
  don't show. Shared apps can't take tweaks (LiveContainer's own rule); make them private first.

## One app ID

Each release has one file, **KestrelOs(version).ipa**. It has no app extensions, so it needs
only one app ID (good for free Apple accounts, which allow 3 at a time). Apps open full screen
instead of in windows, and the share-sheet and launch extensions are left out.

## Updating

Save a GitHub token that can read this repository in **Settings > Software Update**. Kestrel OS
then looks for a new release when you open it and opens SideStore with it. Tap Install there: it
goes over your copy, so apps and data stay. iPadOS doesn't let an app replace itself.

## Installing apps and the certificate

- **Install an .ipa:** Kestrel's Settings > Apps > Install an app (.ipa), or open an .ipa with
  Kestrel OS from the Share menu, or on the Apps screen long-press an empty spot and choose
  Install from IPA.
- **Certificate:** Settings > Signing certificate > Add Certificate (.p12 only), then its
  password if it has one. It's kept in the Keychain and can be removed there.

## Leaving an app

Inside an app, swipe up on the home bar line at the bottom to go home (swipe up and hold
for the app switcher), or tap the black pill at the top (hold it to hide it until that app
closes). Each of these, and the round floating button, can be turned off in Settings >
Multitasking & Gestures. A three-finger tap inside an app always brings the round button
back.

## Credits

- **SourceBox** by **Jonny** is a separate app store app; Kestrel accepts its install links.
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
- The signer in Kestrel Sign is [SideStore](https://github.com/SideStore/SideStore) (AGPL v3.0), in the
  build LiveContainer makes for use inside another app
  ([LiveContainer/SideStore](https://github.com/LiveContainer/SideStore), commit `6c257acf`), unchanged.
  It is based on AltStore by Riley Testut and includes minimuxer, idevice, SideSign and AnisetteKit.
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
- `.github/workflows/`: one workflow that builds `KestrelOs(version).ipa` and posts it to Releases; zContainer's own release workflows were removed.

## Build

Every push to `main` builds `KestrelOs(version).ipa` on GitHub Actions and posts it on the
Releases page. The Kestrel desktop needs iPadOS/iOS 26; on older systems you get a plain app desktop.

Install Kestrel OS directly with SideStore. It can't run inside zContainer or LiveContainer, since it is a container app itself.
