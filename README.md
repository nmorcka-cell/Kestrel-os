# Kestrel OS

Kestrel OS is a pretend operating system that runs as one iPhone/iPad app. It boots, has a lock screen you swipe up, a home screen with widgets and a dock, its own status bar with a live clock and a pretend battery, and ten apps that work:

- **Calculator**: add, subtract, multiply, divide, percent and sign change.
- **Notes**: write, search and delete notes. They are saved on the device.
- **Clock**: world clock, stopwatch with laps, and a countdown timer.
- **Sketch**: draw with Apple Pencil or a finger. Pen, marker, pencil, eraser, colours, undo, redo. The drawing is saved.
- **Snake**: swipe, tap the arrows, or use a keyboard's arrow keys. Keeps your best score.
- **Tiles**: a number-merging puzzle. Keeps your best score.
- **Weather**: a forecast for made-up cities (demo data, not real weather).
- **Checklist**: add, tick off, reorder and delete items. Saved on the device.
- **Settings**: wallpaper, light/dark mode, accent colour, 24-hour time, app names, device name, lock, restart, erase all. Changes apply across the whole OS.
- **System**: device info, uptime, pretend storage, list of apps, restart.

To leave an app, swipe up on (or tap) the bar at the bottom of the screen.

## How the .ipa gets built

You don't need a Mac or Xcode. GitHub's own Mac computers build the app for you:

1. `project.yml` describes the Xcode project. The build uses XcodeGen to turn it into an Xcode project.
2. `.github/workflows/build.yml` runs on GitHub Actions (`macos-26` runner). It builds the app without signing and packs it into `KestrelOS.ipa`.
3. The `.ipa` is published on the repository's **Releases** page as a plain `KestrelOS.ipa` download (and also kept as a zipped "artifact" on the run).

The workflow also works when the whole project is uploaded as one zip file (handy on an iPad, where you can't upload folders). If there's no `project.yml` at the top of the repository, it unzips the first `.zip` it finds and builds from that.

## Steps on an iPad

1. Make a free GitHub account at github.com and sign in.
2. Make a new repository (the **+** menu, then **New repository**). Any name works, for example `kestrel-os`. Tick **Add a README file** so the repository isn't empty.
3. In the repository, tap **Add file**, then **Upload files**, and pick `KestrelOS.zip` from the Files app. Don't unzip it first. (Browser uploads can be up to 25 MiB; this zip is far smaller.) Tap **Commit changes**.
4. Tap **Add file**, then **Create new file**. In the name box type `.github/workflows/build.yml` (typing each `/` makes a folder). Paste the whole contents of `build.yml` into the big box. Tap **Commit changes**.
5. Open the **Actions** tab. A run called **Build IPA** starts by itself after step 4. If it doesn't, choose **Build IPA** on the left and tap **Run workflow**. It takes about 5 to 10 minutes.
6. When the run has a green tick, open the repository's **Releases** (right side of the main page, or under **Code**), open the newest release and tap **KestrelOS.ipa**. That file goes straight into SideStore. Don't use the zipped artifact: SideStore can't read the zip around the .ipa.

GitHub docs: adding files (https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository), running a workflow by hand (https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow), downloading artifacts (https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts). Artifacts are kept for 90 days by default.

## Installing the .ipa (sideloading)

The `.ipa` is not signed. A sideloading app signs it with your own Apple Account when it installs it. SideStore is one option:

- SideStore's prerequisites page (https://docs.sidestore.io/docs/installation/prerequisites) says you need a Windows, Mac, Linux or Chromebook computer **only for the first install**, Wi-Fi, an Apple Account, and the LocalDevVPN app turned on whenever you install or refresh apps.
- Install guide: https://docs.sidestore.io/docs/installation/install. In short: on the computer you use the iloader tool to put SideStore on the iPad over USB. On the iPad you trust the developer profile (Settings, General, VPN & Device Management), turn on Developer Mode (Settings, Privacy & Security), and connect LocalDevVPN.
- With SideStore set up, open it, go to **My Apps**, tap **+**, and pick `KestrelOS.ipa` from Files.

Honest limits with a free Apple Account:

- Apps signed this way stop opening after **7 days**. SideStore refreshes them in the background, or you can refresh by hand; it needs the VPN on and Wi-Fi.
- Apple only lets a free account keep a few sideloaded apps (3) active at once, and SideStore counts as one.
- This build is unsigned on purpose, so it can't go on the App Store as it is.

## Files

```
project.yml                     XcodeGen project description
.github/workflows/build.yml     GitHub Actions build that makes the .ipa
KestrelOS/App                   App entry point
KestrelOS/OS                    Boot, lock screen, home screen, dock, status bar, app window, theme
KestrelOS/Apps                  The ten apps
KestrelOS/Assets.xcassets       App icon and accent colour
```

The app needs iOS/iPadOS 26 or later, because it uses the real Liquid Glass material (glassEffect, GlassEffectContainer and the glass button styles).
