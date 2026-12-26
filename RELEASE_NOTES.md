Kestrel OS 4.2: a home bar instead of the exit button, one Settings app, working built-in JIT, new icons and Kestrel Studio for themes.

**Fixed**
- Built-in JIT turns on now. The JIT module was in the app, just not where the code looked. If JIT still can't start, the JIT page now says which step failed and why.
- One Settings app. The separate container Settings icon is gone; its options are in Settings > Container & Advanced.
- Apps that SourceBox (or another store running inside Kestrel OS) installs come back to the Home Screen and install there, instead of being dropped.

**New**
- Home bar line at the bottom of running apps: swipe up to go home, swipe up and hold to switch apps. Pick the line, the round button or nothing in Settings > Multitasking & Gestures. A three-finger tap always brings the round button back.
- New flat icons for every Kestrel app, plus Light, Mono and Gradient styles and five shapes.
- Kestrel Studio (Settings > Kestrel Studio): import icon packs (a folder of PNGs named by bundle ID or app name; theme folders with IconBundles work too), change any single app's icon, import .ttf/.otf fonts and use them in Kestrel, and hide icon names.

The full numbered feature list is in docs/CHANGELOG.md (158 features, 30 new in 4.2).

KestrelOS-1AppID.ipa needs only one app ID (no extensions; apps open full screen instead of in windows). KestrelOS.ipa has the extensions (4 app IDs). Kestrel OS runs real .ipa apps with zContainer (https://github.com/Jonny-Zhou/zContainer) by Jonny, whose desktop comes from Zeus's zContainer, built on LiveContainer (https://github.com/LiveContainer/LiveContainer) by Duy Tran Khanh, hugeBlack and contributors. All under the GNU AGPL v3.0. Built-in JIT uses StikJIT (MPL-2.0).
