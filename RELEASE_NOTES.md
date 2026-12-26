Kestrel OS 4.4.1: import a settings backup right from Settings > General (Back Up & Restore), as well as from Tinker.

Kestrel OS 4.4: Kestrel Island in Kestrel OS, the Tinker tweak app, page-turn effects and one Settings app.

- **Kestrel Island:** a black island at the top of Kestrel OS shows music, charging and new notifications. Tap it to open it (music gets controls) or hold it for Control Center. In apps you open it still closes the app with a tap.
- **Tinker:** Kestrel's own tweak app. Status bar text, seconds, date, battery percentage and signal icon; island switches; page-turn effects and icon looks; .tendies wallpapers; and back up and restore of all Kestrel settings to a file.
- **Page-turn effects:** Cube, Fade, Shrink, Spin, Tilt, Wave, Scatter, Flip, Zoom Out and Card Stack as you swipe Home Screen pages (Tinker > Home Screen).
- **One Settings:** zContainer's own settings pages now sit inside Kestrel Settings under Apps Engine, and the Settings sidebar is grouped into sections.
- **What can't be done in an app:** tools that change iPadOS itself (the system status bar, the system Dynamic Island on other devices, SpringBoard and Lock Screen settings) restore a modified backup from a computer over USB. No app can do that on the iPad, so Tinker explains it instead of pretending.

The numbered list is in docs/CHANGELOG.md: 25 new in 4.4, 222 in all.

KestrelOS-1AppID.ipa needs only one app ID. KestrelOS.ipa has the extensions (4 app IDs). Kestrel OS runs real .ipa apps with zContainer (https://github.com/Jonny-Zhou/zContainer) by Jonny, whose desktop comes from Zeus's zContainer, built on LiveContainer (https://github.com/LiveContainer/LiveContainer) by Duy Tran Khanh, hugeBlack and contributors. All under the GNU AGPL v3.0. Built-in JIT uses StikJIT (MPL-2.0).
