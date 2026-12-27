# Kestrel OS handover (for an AI agent picking up this repo)

Last updated: 2026-12-27, at Kestrel OS 5.4. Written by the Claude
sessions that built 4.0 to 5.4, for the next agent. Read this file, then
[`docs/CHANGELOG.md`](CHANGELOG.md) and [`docs/iOS26-FEATURES.md`](iOS26-FEATURES.md).

## What this is

Kestrel OS is an iPad app (the owner uses an iPad Pro M5 on iPadOS 26) that looks and
behaves like its own operating system, in the style of iOS 26 / iPadOS 26 (Liquid Glass),
and runs real `.ipa` apps inside it. It is a fork of **zContainer** (by Jonny, built on
**LiveContainer**), so the app engine is LiveContainer's: guest apps run in-process, signed
with the user's certificate.

Everything visual in Kestrel is original. Do not add Apple system files, IPSW contents,
Apple icons, wallpapers, sounds or other Apple artwork. SF Symbols used through SwiftUI are
fine. The owner asked for an "iOS 26 replica"; the agreed scope is an original OS that feels
like iOS 26.

## How it is built and released

- No Xcode and no Mac. Everything builds on GitHub Actions (`.github/workflows/build.yml`,
  macOS runner, unsigned build, then packaged into `.ipa` files).
- Work happens on branch `kestrel-4`. Every push there runs a check build. Pushing
  `kestrel-4:main` builds and publishes a GitHub Release named `build-N` with one file,
  `KestrelOs(version).ipa`: no app extensions, needs one app ID (the owner uses a free Apple ID
  with SideStore). Apps open full screen. The 4-app-ID file was dropped in 4.7 at his request.
- The version is in the `KESTREL_VERSION` file. The build puts it in the release title, the file
  name and `Info.plist` (`KestrelVersion`), where Settings reads it. Also update
  `RELEASE_NOTES.md` and `docs/CHANGELOG.md` for every new version.
- `N` is the newest release's number plus one. Test builds keep the newest release's number.
- Kestrel updates itself through SideStore (`KUpdater` in `KestrelSoftwareUpdate.swift`): it gets
  the download link of the release and opens `sidestore://install?url=...`.
- `build.yml` also accepts `workflow_call` with `ref` and `release` inputs, and writes a
  `KestrelBuild` number into `Info.plist`.
- `auto-update.yml` runs weekly (and by hand). It diffs upstream `Jonny-Zhou/zContainer`
  against the pin in `Scripts/zc/upstream-pin.txt` (baseline `985355f`), applies the
  upstream change on a branch, builds it through `build.yml`, and only if green merges to
  `main` and releases. On conflict or failure it leaves `main` alone.
- The owner installs with **SideStore**. Kestrel cannot run inside zContainer or
  LiveContainer (it is a container itself).
- Build logs keep only error lines. To find errors in a failed run:
  `grep -oE "[A-Za-z+/_]+\.(swift|m):[0-9]+:[0-9]+: error: .*"`. A linker failure only
  shows "linker command failed".
- The owner made the repo **public** on 2026-12-27, so Mac builds are free. Nothing private may go in
  it: no keys, certificates, pairing files, account names or device IDs. Never embed a GitHub token in the app.

## Where the code is

- `LiveContainerSwiftUI/Kestrel/` is all Kestrel code (SwiftUI, `@available(iOS 26.0, *)`,
  types prefixed `K`). The Xcode project uses a synchronized group, so new `.swift` files
  there are picked up without editing the project file.
  - `OS/`: the OS shell. `OSState.swift` (the `AppID` enum: every Kestrel app's id, name,
    symbol, colors, category), `OSRootView.swift`, `Windowing.swift` (windows, menu bar,
    switcher), `AppWindow.swift` (`AppID.content` switch that shows each app, and
    `KAppBackdrop`, the tinted glass background every app gets), `LockScreen.swift`,
    `ControlCenter.swift`, `KNotifications.swift`, `Spotlight.swift`, `StatusBar.swift`,
    `KestrelIsland.swift` (the black island at the top), `Wallpaper.swift`, `Widgets.swift`,
    `Theme.swift`, `Glass.swift`, `KestrelHost.swift` (`KestrelDesktopHost`, the bridge to
    zContainer: `KestrelBridge.shared.installIPAs`, pending install links, display filters).
  - `Apps/`: the built-in apps (Files, Photos, Camera, Music, Browser "Glide", Notes,
    Reminders, Calendar, Clock, Weather, Calculator, Maps, Translate and AI apps in
    `IntelligenceApps.swift`, Journal, Voice Memos, Preview, Toolbox, Tinker, Kestrel Store,
    Settings, Credits) and the Settings pages (`SettingsApp.swift`,
    `KestrelPowerSettings.swift`,
    `KestrelSoftwareUpdate.swift`, `KestrelStudio.swift`, `KestrelSystemExtras.swift`).
  - `Icons/`: icon artwork (`KArt-<app id>.png` and `-fg.png` with a clear background), made
    by `Scripts/icons/draw.py`. A new Kestrel app needs both files.
  - `Library/` (App Library), `Studio/` (themes, `KLiveWallpaper`), `LockScreen/`,
    `ControlCenter/` (`KControl` lists the controls, `KControlRunner` runs them) and
    `OS/Expose.swift`, all from 4.8.
  - `Sign/`: Kestrel Sign (4.9). It is the interface, storage and queue; zContainer's engine
    still does the signing (ZSign). The engine signs and opens apps with one certificate at a
    time and reads it from the app group, so the one in use is copied there with its password;
    the rest stay in the Keychain. Don't remove that copy, or apps stop opening. Guest apps
    run inside Kestrel's process and don't use provisioning profiles of their own.
  - `Sign/KSigner.swift` and `Sign/KSideloadPage.swift` (5.1): the signer for the iPad's own Home
    Screen. See "The signer" below.
  - `OS/KLook.swift` has the shared look: `kCard()` for content, `KSymbolTile`, `KPageHeader`
    and `KBackdropArt`. Glass is only for things that float. Put `.kPage()` on each page inside
    a navigation stack or the backdrop is hidden; sheets use `.scrollContentBackground(.visible)`.
    The `ui-preview` branch has a workflow that builds the apps for the simulator and pushes
    screenshots to `ui-shots`.
  - `Fix/`: the Troubleshooter (5.3). See "The Troubleshooter" below.
  - `Colors/`: `KPalette` holds every color people can change and `KPaletteStore` keeps it. Read
    app colors through `palette.colors(for:)` and `palette.tint(for:in:)`, not `app.colors`.
  - `Arcade/`: the games. Their rules are plain Swift without SwiftUI, like `KRGB`, `KPalette`
    and `KToolMath`, so they can be compiled and tested on Linux.
  - `OS/KTimers.swift` holds the timer, stopwatch and focus timer. `OS/KIslandActivity.swift`
    lists what the island can show, in order.
  - `Home/`: Kestrel items on zContainer's Home Screen (`KestrelHomeApps.swift` lists which
    Kestrel apps appear), custom widgets, page-turn effects.
  - `Terminal/` (5.4): see "Terminal and Linux" below. `KTerminalScreen.swift` is the only file that
    imports SwiftTerm (its `Color` clashes with SwiftUI's) and it isn't tied to Linux: give it `feed` and
    `onType` to use it for something else.
  - `LockScreen/KLockCode.swift` (5.4): the passcode, doodle and pattern. `KDoodle.swift` compares
    drawings, `KPadStyle.swift` is the look, `KLockPad.swift` the screen, `KLockCodePage.swift` the settings.
  - `HomeMenus/` (5.4): the three home menus. See "Home menus" below.
  - `Extra/` (5.4): Codepad, Dropzone, Keyring, Pulse and archives.
  - `Perch/`: the Sileo-style tweak store and its Terminal.
- To add a Kestrel app: add a case to `AppID` in `OSState.swift` and to each of its switches
  (name, symbol, colors, category), add it to `AppID.content` in `AppWindow.swift`, and to
  `KestrelHomeApps.ids`.
- `TweakLoader/` (Objective-C) runs inside guest apps. `HomeButton/LCHomeButtonViewController.m`
  holds the in-app home bar line, the round exit button and the island, which is `LCKestrelIslandView.m`. A new `.m` file in
  TweakLoader must be added to its `membershipExceptions` list in `project.pbxproj`.
  `UIKit+GuestHooks.m` handles URLs opened by guest apps and the audio fix. TweakLoader
  cannot link host classes directly; call them through `NSClassFromString`, e.g.
  `[(id)NSClassFromString(@"LCSharedUtils") relaunchHostProcess]`.
- zContainer's own UI (`LiveContainerSwiftUI/Home`, `Settings`, `Onboarding`, ...) is still
  there. Its Home Screen is Kestrel's real Home Screen since 4.0. Its settings pages are
  reached from Kestrel Settings > Advanced (`Settings/Advanced/EngineOptions.swift`), which is also the
  whole of Settings in safe mode. In 4.9 the owner had everything visible about zContainer and
  Zeus removed except the credits: the engine's Settings pages, the Zeus pages and JIT link, the
  first-launch setup, the offer to update to plain zContainer, the SideStore translator and the
  alternate icons. Don't bring them back. `ZeusShared/` and `HomeRouter+ZeusRequests` stay,
  unseen, because SourceBox sends its installs that way; app group and keychain names stay
  because changing them would lose data. `auto-update.yml` leaves files deleted here deleted.
- Settings are mostly `UserDefaults` keys with prefixes `os.`, `tinker.`, `studio.`,
  `display.`, `tool.`, `app.`, `kestrel.`, `store.`. Tinker's backup/restore exports these.

## Main features as of 5.4

440 features are numbered in `docs/CHANGELOG.md`, with no duplicates counted. Highlights:

- Kestrel desktop on zContainer's Home Screen: folders, jiggle editing, dock, App Library,
  Kestrel widgets and a custom widget maker, page-turn effects (10, Cylinder-style).
- Lock screen with customizing and an optional passcode, Notification Center (top-left
  swipe), Control Center (top-right swipe), Focus, Spotlight, iPad windows with a menu bar.
- Kestrel Island: a black island at the top of Kestrel (notifications, installs,
  charging, recording, timers, music; tap to expand, hold for Control Center). Inside guest
  apps it shows time, battery or music; tap for Home, Switch and Hide, hold to go home.
- Leaving apps: home bar line (swipe up for home, up and hold for the switcher), the island
  pill, or the round button. Each can be turned off in Settings > Multitasking & Gestures.
  A three-finger tap inside an app always brings the round button back, so the user can
  never get stuck.
- Settings: grouped sidebar; Apps & Signing (any .p12 from the same team as Kestrel's own
  signature; SideStore can export one); App Manager (change bundle ID, JIT, export or clear
  data); JIT (built-in StikJIT module, pairing file, LocalDevVPN, developer disk image; on
  M5 chips only apps that support iOS 26 script JIT benefit); Software Update (reads
  Releases with a read-only GitHub token the user pastes, stored in the Keychain); Back Up &
  Restore under General; Sounds (apps play sound in Silent Mode, switchable).
- Kestrel Studio: icon packs, single-app icons, fonts, icon shapes, labels, wallpapers
  (23+ built in, maker, custom from Photos/Files).
- Tinker (Nugget-inspired, Kestrel-only): status bar text, seconds, date, hide battery % or
  signal, island options, page effects, `.tendies` wallpaper import, settings backup.
- Kestrel Store: SideStore/AltStore-format JSON sources. Built-in source is
  `https://apps.altstore.io` (only official, free apps). Users can add or remove their own
  sources. GET downloads the `.ipa` and installs it with `KestrelBridge.shared.installIPAs`.
  Never add pirated, cracked or modded App Store apps to the built-in source.
- Perch: APT repo browser that installs `.deb` app tweaks and jailbreak `.app` packages into
  guest apps through LiveContainer's TweakLoader; `.deb` and `.dylib` from Files too.
- Terminal (real Alpine Linux, emulated), Codepad, Dropzone, Keyring and Pulse (5.4).
- Doodle, pattern and passcode styles on the lock screen, and three home menus (5.4).
- Toolbox: 20 everyday tools. Display filters (Warm Screen, Grayscale, Extra Dim).
- SourceBox (Jonny's Chinese store app) works with Kestrel: Kestrel registers the
  `zcontainer` and `livecontainer` URL schemes, and when SourceBox runs inside Kestrel its
  `install` and `zeus-request` links relaunch to the Kestrel home and install there
  (`KestrelPendingInstallURL`, `KestrelPendingZeusURL`, handled in `HomeRouting.swift` and
  `KestrelHost.swift`). If the real zContainer or LiveContainer is also installed, iPadOS
  decides which app gets those links.

## The signer (5.1)

- It is SideStore itself: `Resources/Frameworks/SideStoreApp.framework`, LiveContainer's build of
  commit `6c257acf` turned into a library. `build.yml` checks its checksum and copies it into the app.
  `Scripts/signer_provenance.py` (workflow "Check the signer's origin") compares it with LiveContainer's
  own release. Don't edit the binary: `SSBootShim` calls into it at fixed addresses.
- It runs as a guest (`selected=builtinSideStore`) in classic mode: Kestrel's process ends and
  starts again as the engine. Its home is `Documents/SideStore`, its database is in Kestrel's app
  group. `SideStoreSupport/SideStoreHooks.m` adapts it; `KSigner.swift` hands it the .ipa, the pairing
  file, the certificate and the anisette choice (`kestrel.signer.anisette`, applied at its start).
- Keep these as they are, each was a real hazard: its source feed is `docs/signer-source.json`
  (zContainer's feed has the same bundle ID and would replace Kestrel), and the version in it must equal
  `CFBundleShortVersionString`; no window mode without `LiveProcess.appex` (launch loop); no tweaks or
  translator in its process (the password is typed there); `KSLogSafeLine` before anything is logged;
  detailed logging off at every start; no UDID for guest apps; no `sidestore` URL scheme (it belongs to
  the owner's own SideStore, which Kestrel's updater opens); no icon of its own (`showsIcon`).
- Kestrel OS itself is hidden from the engine's My Apps and Refresh All (`KSEngineID` in
  `SideStoreHooks.m`). The engine works out the host app's ID and app groups from the signed copy, so
  it would register `app.reiko.zcontainer.<team>` and `group.app.reiko.zeus.<team>.<team>`, then show
  a new date for an app it never refreshed. Kestrel OS is refreshed by whatever installed it.
- Entitlements (5.2, `Sign/KEntitlements.swift`): the engine signs with what is in both Apple's profile
  and the main program's own signature, so a choice only counts when it's in the signature before the
  engine sees the file. `KSigner.handOver` writes a changed copy with an ad-hoc signature
  (`LCUtils.adhocSignProgram`). Free teams get App groups and Inter-App Audio (`freeFeatures` in
  SideSign's Feature.swift); Apple's own table of who gets what is at
  developer.apple.com/help/account/reference/supported-capabilities-ios. Many paid feature names in
  SideSign look like guesses, so the page promises only Game Center and push there.
- `docs/signer-source.json` points at a release file. Update its download link with each release.
- The 1 App ID version has no `LiveProcess`, so the signer can't refresh in the background, and
  built-in JIT can't run either (`ZCJITSpawner` needs the same extension).
- Never test with a real Apple Account, and never ask the owner for the password or a code.

## Terminal and Linux (5.4)

- iPadOS doesn't let an app start other programs, so there is no shell to open. The Terminal app runs
  Alpine Linux (32-bit x86) on iSH's emulator instead, in Kestrel's own process, without JIT.
- `Linux/` builds it: `pins.txt` names the iSH commit and the Alpine file with its checksum, `kl.c` puts a
  small C interface (`KestrelLinux.h`) on it, `build.sh` makes `KestrelLinux.framework`, and `build.yml`
  puts that with `alpine.tar.gz` into the app. Kestrel opens it with `dlopen` (`KLinuxEngine.swift`).
- The workflow "Linux engine" tests it on a Linux computer and a Mac with real programs. Run it after any
  change in `Linux/`. Node may crash as it ends there; that test only looks at what it printed.
- One system lives in `Library/Application Support/Kestrel/Linux/alpine`. It starts once per launch and
  can't start again after `halt` until Kestrel is opened again.
- `TweakLoader/KestrelGuestTerminal.m` gives terminal apps you install the same Linux: when the real
  `openpty`, `forkpty` or `posix_spawn` fails, the app gets a socket pair with a shell behind it. The
  "child" is the app's own process number on purpose, see the comment in `new_forkpty`. It does nothing in
  apps that never ask. Off switch: Terminal > Settings (`KestrelGuestLinuxOff` in the shared defaults).

## Home menus (5.4)

- `os.homeMenu` is `zcontainer` (default), `kestrel` or `livecontainer`. `KHomeMenuHost` wraps the
  springboard in `Home/Screen/HomeScreenView.swift` and keeps it mounted under the other two, because the
  rest of the app takes its measurements and its first-frame mark from it.
- The owner asked for the **original** zContainer menu (the Zeus team's), not Jonny's. The layout engine
  stays Jonny's, so saved layouts keep working and icons can sit anywhere. Back from the original:
  `Home/Widgets/`, the gallery and the opening zoom. Taken out: Jonny's push-in, particle animations, update
  banner and unopened dots. Don't bring those back; `auto-update.yml` skips the menu's folders.
- An original widget is saved in its item's id, `z<kinds>-<size>-<uuid>` (`HomeWidget.swift`).
- `Views/AppList/LiveContainerList/` is LiveContainer's own app list, from the commit before zContainer
  removed it.

## The lock (5.4)

- It locks Kestrel only. The secret is one Keychain item for this device: a PBKDF2 hash of the passcode, and
  the points of the doodle and pattern (a drawing is never the same twice, so it can't be a hash).
- The passcode is needed before a doodle can be set, always works, and is the only way after 5 wrong tries.
  Don't add anything that reads, skips or guesses it.

## The Troubleshooter (5.3)

**Report every error a person can see.** One call, from any thread:

```swift
KTrouble.report(.terminal, code: "ALPINE-START", message: error.localizedDescription,
                fix: "Restart the terminal.",          // only if you know better than the general rules
                app: nil, doing: "Starting Alpine Linux", details: ["exit code 127"])
someView.reportsTrouble(.widget, code: "WIDGET-LOAD", problem)   // for a view with `@State var problem: String?`
```

- `code` is short and never changes; the same code, message and app count as one problem. `message` is the exact
  error. Put facts in `details`, never passwords or codes, even though they are filtered when copied.
- From a running app's process, TweakLoader, the signer or a Wine process, the Swift side isn't loaded. Use
  `[NSClassFromString(@"KSRun") reportProblem:@{@"area": @"windowsApp", @"code": @"WINE-START", @"message": text}]`
  (keys in `KSRun.h`). Kestrel reads it when it next comes to the front.
- Areas are in `KProblemArea` (`Kestrel/Fix/KProblem.swift`). `terminal`, `widget` and `windowsApp` are there for
  the parts that are being built.
- To explain an error, add a rule to `KProblemGuide.rules` and a line to `known` in `Scripts/troubleshooter/main.swift`.
  Rules run in order, most exact first, on `message` and `details`, never on log lines. Leave `cause` nil when it isn't known.
- `Scripts/troubleshooter/test.sh` tests the rules, the privacy filter and the message on Linux
  (workflow "Test the Troubleshooter's rules", under a minute). `KProblem`, `KProblemGuide`, `KRedactor` and
  `KChatbotMessage` must stay free of SwiftUI for that. Anything private that slips through gets a line in `hidden`.

How it knows about crashes: `LiveContainer/KSRun.m` keeps one small file-backed record per process (what runs, whether it's
on screen, the signal, the library that crashed). The next start reads it. A run counts as a problem only if it crashed or
ended while on screen. **Before Kestrel ends its own process on purpose, call `KSRunLeaving()`**, or the next start calls
it a crash; `relaunchHostProcess` and `launchToGuestAppWithClassicMode:` already do. An app that sets its own signal
handlers replaces ours, and iPadOS can kill a process without a signal; then it says "closed suddenly" and that the cause
isn't known. `MetricKit` adds iPadOS's own report if one comes.

Fix buttons (`KFixAction`, `KFixRunner`) never delete or revoke anything, and ask first when they change an app.
Hidden apps are never named. Nothing is sent: only Copy and Share.

## What cannot work inside an app (and was told to the owner)

- Nugget's system tweaks and its "restore": they change iPadOS by restoring a modified
  backup from a computer over USB. No sideloaded app can do that on the device. Tinker
  only changes Kestrel itself and says so.
- Cylinder Reborn: a jailbreak SpringBoard tweak. Kestrel has its own page effects instead.
- SpringBoard, Lock Screen and system-daemon tweaks, themes for iPadOS itself, anything
  needing a jailbreak.
- Android APKs: zContainer removed its Android support in 2.0.0.71; there is no code for it.
- Encrypted (FairPlay) App Store `.ipa` files and pirated or modded apps: not supported, and
  not to be added.
- Widgets of apps installed in Kestrel: iPadOS only runs widget extensions of apps on its own Home Screen.
  Loading one in the app's process is an untried idea; see the task notes. Never show a made-up stand-in.
- Real phone calls, iMessage, FaceTime, Wallet, real system-wide settings: an app can only
  show its own versions.
- SourceBox itself stays in Chinese: its source is not public and has no license, so it was
  not modified.
- Nothing in 4.0 to 5.4 has been tested on a real device by the agents; only CI builds pass.
  The owner tests on his iPad and reports bugs.

## Credits and license (keep these)

- **zContainer** by Jonny ([@Jonny-Zhou](https://github.com/Jonny-Zhou)); its desktop design
  from Zeus's zContainer ([getzeusapp/LiveContainer](https://github.com/getzeusapp/LiveContainer)).
- **LiveContainer** by Duy Tran Khanh ([@khanhduytran0](https://github.com/khanhduytran0)),
  SwiftUI interface by [@hugeBlack](https://github.com/hugeBlack), and contributors.
- **SourceBox** by Jonny (external app; Kestrel only accepts its links).
- **SideStore** (AGPL v3.0) by the SideStore team, based on AltStore by Riley Testut: the signer.
- **The original zContainer menu** by the Zeus team; **iSH** by Theodore Dubois and contributors (GPL v3.0);
  **Alpine Linux**; **SwiftTerm** by Miguel de Icaza (MIT). Their texts are in `Resources/Licenses`.
- StikJIT (MPL 2.0), SideStore support code, OpenSSL, ElleKit's CydiaSubstrate, zsign,
  litehook.
- The whole project is **AGPL v3.0** (`LICENSE`). The in-app Credits app must stay.
  Files changed for Kestrel carry a `// Modified for Kestrel OS on <date>` line.

## Working with the owner

- The owner (Nicholas) writes short, excited requests and tests each build on his iPad.
  Keep replies plain and short, release a build for each round, and give an honest feature
  count (he asked for "300+ features"; count only real, distinct ones).
- Do not change who can see the repo, invite anyone or change account settings.
