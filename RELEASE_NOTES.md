Kestrel OS 4.3.2: bug fixes.

- With the home bar line or Off picked, the round button no longer pops back every time you touch the screen. A three-finger tap still brings it back.
- The home bar line now only takes touches in the thin strip at the very bottom, so tab bars and buttons near the bottom of apps work again.
- Opening Toolbox no longer asks to paste every time. Clipboard History saves only when you tap Save.
- The Focus Timer counts down steadily instead of speeding up after you change a setting.
- A damaged custom widget setting can no longer crash the widget editor.

Kestrel OS 4.3.1: Software Update and weekly automatic updates, plus everything in 4.3.

**Software Update (new in 4.3.1).** Every Monday GitHub checks zContainer for new code, builds Kestrel OS with it and posts a new version only if the build works. In Settings > Software Update, paste a read-only GitHub token once (the steps are on that page), then check, download and install new versions with SideStore.

Kestrel OS 4.3: Kestrel Island, plus a Toolbox app, a lock screen passcode and screen filters.

**Kestrel Island.** A small black pill sits at the top of every app you open. Tap it to close the app and go home. Hold it to hide it until you close that app; the next app shows it again. Turn it off in Settings > Multitasking & Gestures. The home bar line and the three-finger tap still work.

**Turn things off.** In Settings > Multitasking & Gestures you can switch off Floating Windows (apps open full screen), the Top Menu Bar, the Round Button on the Home Screen and Kestrel Island, each on its own. A three-finger tap inside an app always brings a way home back.

**Also new**
- Toolbox app with 20 tools: unit converter, tip and split, QR code maker, code and text scanner, level, focus timer, habits, countdowns, dice and random picks, text tools, color mixer, device info, clipboard history, password maker, ruler, Morse code, encode and decode, date calculator, lap counter and tally counter.
- Lock screen passcode (Settings > Lock Screen).
- Warm Screen (with a night schedule), Grayscale and Extra Dim (Settings > Display & Brightness).

The numbered feature list is in docs/CHANGELOG.md: 5 new in 4.3.1, 34 in 4.3, 197 in all.

KestrelOS-1AppID.ipa needs only one app ID. KestrelOS.ipa has the extensions (4 app IDs). Kestrel OS runs real .ipa apps with zContainer (https://github.com/Jonny-Zhou/zContainer) by Jonny, whose desktop comes from Zeus's zContainer, built on LiveContainer (https://github.com/LiveContainer/LiveContainer) by Duy Tran Khanh, hugeBlack and contributors. All under the GNU AGPL v3.0. Built-in JIT uses StikJIT (MPL-2.0).
