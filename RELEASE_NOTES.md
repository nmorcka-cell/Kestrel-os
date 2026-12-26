Kestrel OS 4.1: fixes from your testing, plus a big batch of power features.

**Fixed**
- Buttons in Kestrel Settings and other Kestrel apps work again. A tap catcher over every window was swallowing taps.
- Closing apps works: the red close button, the window menu and Exposé close their windows. Holding the exit button closes every app.
- The exit button never vanishes. It fades when you leave it alone instead of hiding. If it's off or you can't see it, tap the screen with three fingers inside the app and it comes back. You can also turn it on in Settings > Multitasking & Gestures or with the new Exit Button control in Control Center.

**New**
- App Manager (Settings > App Manager): change an app's bundle ID (and restore the original), turn on Launch with JIT, show or hide the exit button, add tweaks, export the app's data as a .zip to Files > Exports, or clear its data.
- Built-in JIT through LocalDevVPN (Settings > JIT): import your pairing file, connect LocalDevVPN, download the developer files once, and turn on Launch with JIT for an app. Uses StikJIT (MPL-2.0).
- 23 new original wallpapers in 8 styles (mesh, rings, waves, aurora, dots, stripes, horizon, glow), a wallpaper maker, pictures from Files, and your Kestrel wallpaper now goes on the Home Screen too.
- Custom widgets: Edit > Add Kestrel Widget > Custom. Pick text, a font, the time, date, battery, a photo or colors, and up to four app shortcuts. Hold the widget and tap Edit Widget to change it.
- Install .deb and .dylib tweaks straight from Files, in Perch (From Files tab) and Settings > Apps & Signing.
- SourceBox and other app stores that send apps to zContainer or LiveContainer now find Kestrel OS and install into it.
- Tweak, module, JIT, update and Tendies screens are in English now.
- Sound works in Silent Mode: apps and games that went quiet when your iPad was set to Silent now play sound, and so do videos and web pages in Kestrel. Turn it off in Settings > Sounds & Haptics if you want Silent Mode to mute them.

KestrelOS-1AppID.ipa needs only one app ID (no extensions; apps open full screen instead of in windows). KestrelOS.ipa has the extensions (4 app IDs). Kestrel OS runs real .ipa apps with zContainer (https://github.com/Jonny-Zhou/zContainer) by Jonny, whose desktop comes from Zeus's zContainer, built on LiveContainer (https://github.com/LiveContainer/LiveContainer) by Duy Tran Khanh, hugeBlack and contributors. All under the GNU AGPL v3.0.
