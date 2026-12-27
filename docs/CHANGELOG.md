# Kestrel OS changelog

Every line is a real, separate feature you can see or use. Small variations of one thing (like each color of the same picker) are not counted twice. Numbers restart in each section.

## 5.4

Terminals and Linux

1. Terminal, a new app: a real Alpine Linux shell, emulated inside Kestrel OS.
2. Install Linux software with `apk`, or with one tap from the Software page.
3. Tabs, each with its own shell.
4. Your Kestrel Files inside Linux, at `/mnt/kestrel`.
5. Terminal themes, fonts, text size and cursor styles.
6. A row of extra keys: Esc, Ctrl, Alt, arrows and signs.
7. Saved commands.
8. Saved SSH servers.
9. `open`, `edit` and `notify` in Linux open pages and files in Kestrel apps or post a Kestrel notification.
10. Back up Linux to a file, restore it, or use another 32-bit x86 Linux.
11. Terminal apps you install, like NewTerm, get a shell in this Linux when iPadOS refuses them one.
12. Perch's Terminal runs any Linux command, pipes included, beside its own.

Lock Screen

13. Doodle: unlock Kestrel by drawing. You draw it three times to set it, and choose how exact it has to be.
14. Pattern: join dots on a grid of 3, 4 or 5.
15. Passcodes of 4 digits, 6 digits, any length, or letters.
16. Eight ready-made passcode styles.
17. Your own passcode style: key shape, look, color, numbers, letters, entry dots and press effect.
18. Passcode layouts: middle, dial, left thumb or right thumb.
19. Mix up the numbers each time.
20. Your own words above the keys.
21. Ink styles and colors for doodles.
22. Face ID or Touch ID on Kestrel's Lock Screen.
23. Lock by itself after you leave Kestrel, at once or after a while.
24. A growing wait after wrong tries.

Home

25. Choose the home menu: zContainer's, Kestrel's own or LiveContainer's list.
26. Kestrel's own home menu, with your apps in any order, a dock and widgets.
27. LiveContainer's app list as a home menu, with its search, sorting and app settings.
28. The original zContainer's widgets are back: Calendar, Maps, News, Photos and Reminders.
29. Three sizes for each, changed from its menu.
30. Stacks: several of those widgets in one place.
31. The original widget gallery.
32. The original opening animation, where an app grows out of its icon.

New apps and tools

33. Codepad, a code editor with colored code for many languages.
34. Run a file from Codepad in Linux.
35. See web pages and Markdown from Codepad as you write them.
36. Find and replace, go to line, and comment lines in Codepad.
37. Dropzone: send files between Kestrel and any computer or phone on your Wi-Fi, with a PIN.
38. Send text to Kestrel from Dropzone's page.
39. Keyring: two-factor codes, from a QR code, a picture or a setup key.
40. Passwords in Keyring, locked with Face ID or your Kestrel passcode, with a password maker.
41. Pulse: processor, memory, storage, network and battery, live.
42. Pulse lists what runs in Linux and can end it.
43. Files: compress and uncompress .zip, .tar.gz, .7z and more.
44. Files: open a folder in Terminal, and text and code in Codepad.

Also changed, not counted: all of Kestrel's app icons are redrawn, and there are five for new apps. The home screen no longer has zContainer's newer push-in effect, particle animations or update banner.

## 5.3

1. Settings > Troubleshooter: failed installs, signing errors, app crashes and other problems in one list, for 30 days.
2. A plain explanation, the likely cause and steps to try for more than 40 kinds of errors. When Kestrel OS doesn't know the cause, it says so.
3. Crashes are noticed: after an app or Kestrel OS closes by itself, the next start says which one it was and how it ended.
4. A notification after a crash that opens the explanation.
5. Fix buttons: sign the app again, open it again, ask for JIT, or go to the right screen.
6. Turn off one app's tweaks from a problem, and turn them on again later.
7. A checkup of the certificate, Kestrel OS's own signature, storage, internet and JIT.
8. Copy for AI: a ready message for your AI chatbot with the exact error, the versions, your setup and a clear question. You see it and can change it first.
9. Passwords, codes, email addresses, device numbers, certificate names and your own file names are taken out of the message and the log.
10. Describe a Problem, for things that don't work but show no error.
11. A longer log file to share.
12. Get Help in error alerts.

Also: it works in safe mode, from Settings there. Crash reports from iPadOS are added when iPadOS hands them over.

## 5.2

1. An Entitlements page for each .ipa: what it asks for, and what Apple allows your account.
2. Switches to leave out what an app asks for.
3. Add Game Center or push notifications, for paid developer accounts.
4. Let an app play audio, follow your location or fetch in the background.
5. Apple's list of what only paid accounts get.

## 5.1.1

No new features. Fixes for 5.1: the signer no longer lists Kestrel OS itself, because refreshing it there reported success without doing it, and only the chosen anisette server is tested when the list opens.

## 5.1

1. Kestrel Sign > Home Screen: put an .ipa on the iPad's own Home Screen, outside Kestrel OS.
2. Sign in with an Apple Account, with a two-factor code from a trusted device, a text or a call.
3. A list of anisette servers to pick from.
4. Add your own anisette server, checked before it's kept.
5. Test how fast each server answers.
6. Get SideStore's public server list again, keeping your own.
7. Make anisette on the iPad instead of asking a server.
8. A switch for trying other servers when yours fails.
9. What an anisette server gets, in plain words.
10. Reset anisette data.
11. A setup list that ticks itself off: LocalDevVPN, pairing file, anisette and certificate.
12. Import a pairing file for the signer, or use the one from JIT.
13. Use Kestrel Sign's certificate in the signer, so none has to be made or revoked.
14. A warning before signing in about what can happen to certificates.
15. Your Home Screen apps with rings that count down to their refresh.
16. Reminders before a Home Screen app runs out.
17. Sign Out, which clears the account, session and certificate copy from the Keychain.

Also changed, not counted: the signer is SideStore's engine, which was in the source since 4.0 but never in the app. No tweaks load into it, its log leaves sign-in details out, the device's UDID is no longer handed to apps, and its update feed is Kestrel's instead of zContainer's. JIT messages that were in Chinese are in English, and say that built-in JIT needs an extension the 1 App ID version leaves out.

## 5.0

1. Any color you like as the accent.
2. One color for all of Kestrel OS, or each app its own.
3. A color of its own for any single app.
4. Backdrop styles: Mesh, Gradient, Solid or None.
5. A slider for how much color backdrops have.
6. A second backdrop color.
7. Suggestions for colors that go well with yours.
8. Window button colors: classic, accent, gray or your own three.
9. A colored edge around windows.
10. Color in cards.
11. A slider for how solid cards are.
12. A colored edge around Kestrel Island.
13. Your own color for the status bar.
14. Nine ready-made palettes.
15. Save your own palettes.
16. Surprise Me makes a random palette, with Undo.
17. Match My Wallpaper takes the colors from your wallpaper or photo.
18. Color codes to share a palette with someone.
19. A live preview in light and dark.
20. Arcade, a new app with best scores: Merge.
21. Minefield, with three levels and flags.
22. Snake, with three speeds and arrow keys.
23. Pairs, with 6, 8 or 12 pairs.
24. Three in a Row against Kestrel, with three levels.
25. Lights Out.
26. Slide, from 3 by 3 to 5 by 5.
27. Code Breaker.
28. Merge keeps your game when you close it.
29. Metronome, with tap tempo and bars.
30. Sleep Sounds: white, pink and brown noise, ocean and fan, with a stop timer.
31. Breathing patterns.
32. Sound Meter.
33. Scoreboard.
34. Picker Wheel.
35. Percent, discount and change calculator.
36. Aspect Ratio calculator.
37. Numbers as Roman, binary, octal, hexadecimal and words.
38. Reaction Test.
39. Color Contrast checker.
40. Rays wallpaper style.
41. Bubbles wallpaper style.
42. Grid wallpaper style.
43. Peaks wallpaper style.
44. Eight new wallpapers in the new styles.
45. Colors, Arcade and Sleep Sounds controls for Control Center.

Built together with 4.8 and 4.9, which were never released on their own.

## 4.9

1. A dashboard with your certificate, what expires when, app and signing counts, and what needs attention.
2. Keep several certificates and switch between them.
3. Certificate details: team, dates, serial number and Apple's validity answer.
4. Rings that count down the days left.
5. Plain explanations for missing, expired and other-team certificates.
6. Import provisioning profiles and see their app ID, team, devices, permissions and end date.
7. A countdown for Kestrel OS itself, from its own profile.
8. An .ipa library, so you can install a file again without finding it.
9. App details for each .ipa: icon, bundle ID, version, size and the iOS it needs.
10. Status for each .ipa: not installed, installed, update ready or encrypted.
11. A check for App Store encryption before you install.
12. Pick a certificate for one install.
13. Install many .ipa files at once.
14. A signing queue with progress that you can stop.
15. Sign one installed app, or all of them, again.
16. Signing history with the reason for each problem.
17. Signing presets.
18. Notifications 7, 3 and 1 days before something expires.
19. Back up certificates to a password-locked file, and restore them.
20. Storage used by apps and .ipa files, with cleanup.
21. Kestrel Island shows the timer, with pause and cancel.
22. Kestrel Island shows the stopwatch, with laps.
23. Kestrel Island shows the Toolbox focus timer.
24. Kestrel Island shows a voice recording, with a stop button.
25. Kestrel Island shows installs and signing.
26. A small second bubble when two things are going on.
27. Tap the quiet island for the time, battery and five shortcuts.
28. The island in apps shows the time and battery.
29. The island in apps shows what the app is playing.
30. The island in apps opens with Home, Switch and Hide.
31. Timers, the stopwatch and the focus timer keep going when you close their window.
32. Tweaks made for libhooker and ElleKit can load too, not only Substrate ones.
33. Tweak load errors start with a plain explanation.
34. A full-screen Now Playing view in Music, with shuffle, repeat and a scrubber.
35. Weather skies with sun, stars, clouds, rain or snow that follow the hour and the condition.
36. Feels Like, Wind, Humidity and Chance of Rain in Weather (demo numbers, like the rest of it).
37. Timer presets from 1 to 60 minutes.
38. Fastest and slowest lap in the stopwatch.
39. An All Tools home page in Toolbox.
40. Counts for each smart list in Reminders.
41. Swipe between months in Calendar.

Changed: Kestrel Sign replaces the certificate and install sections in Settings and the Zeus step at first launch. In apps, a tap on the island opens it instead of closing the app; hold it to go home.

New look: windows are one piece from title bar to edge with bigger buttons to hit, and Settings, Weather, Clock, Music, Reminders, Calendar, Toolbox, Voice Memos, Journal, Kestrel Store and Kestrel Sign share new cards, colored tiles and page headers.

Removed: everything about zContainer and Zeus outside Credits. That is the old settings pages, the Zeus pages and Zeus as the JIT tool, the first-launch setup, the SideStore translation tool and the extra app icons. Settings > Advanced keeps the useful options.

Fixed: Kestrel OS no longer offers zContainer's updates as its own; installing one would have replaced it. The tinted backdrops from 4.5 were hidden behind a white layer inside apps and now show. Clock and Calculator buttons were nearly black in dark mode. Generated song covers no longer change color at each launch. Turning off the round exit button no longer removes the island and home bar line in apps. Tweaks that ask for `/usr/lib/libsubstrate.dylib` are now redirected; before, the new name didn't fit and they were left broken. Tweaks can be signed with a certificate that has no password.

## 4.8

1. App Library, with folders by kind for Kestrel's own and installed apps.
2. Recently Added folder.
3. Suggestions folder from the apps you use.
4. App Library search.
5. A to Z app list with a letter strip.
6. Open the App Library with a swipe in from the right edge of the Home Screen.
7. Exposé moves your real, live windows into place instead of showing icons.
8. Swipe a window up in Exposé to close it.
9. Tile All in Exposé lays windows side by side.
10. Press and hold a window in Exposé for its window menu.
11. Themes: nine Kestrel looks that set wallpaper, icons, glass, colors and clock together.
12. Live theme preview of the Home Screen and Lock Screen before you use it.
13. Animated wallpapers on the Home Screen and Lock Screen.
14. Animation speed.
15. Theme maker with a live preview.
16. Save the look you have now as a theme.
17. Undo the last theme.
18. Saved lock screens to switch between.
19. Any color for the lock screen clock.
20. Lock screen clock size.
21. Three more clock fonts: Wide, Heavy and Slanted.
22. Date choices on the lock screen, or no date.
23. Your own words under the clock.
24. Reminders lock screen widget.
25. Notifications lock screen widget.
26. Time Until Charged lock screen widget.
27. Pick what both lock screen buttons do.
28. Dim the lock screen wallpaper.
29. Blur the lock screen wallpaper.
30. Control Center pages.
31. Small and wide controls, and a full-width music player.
32. Drag controls to rearrange them.
33. Searchable gallery of controls to add.
34. The big Control Center pieces can be moved and removed too.
35. Eight new controls: App Library, Themes, Animated Wallpaper, Notifications, Files, Glide, Toolbox and Kestrel Store.

Fixed: the lock screen camera button no longer opens Camera behind the passcode pad.

## 4.7

1. Kestrel OS looks for a new version by itself when you open it (with your GitHub token saved).
2. Update Now opens SideStore with the update, which installs over your copy and keeps your apps and data.
3. Update Automatically: opens SideStore with a new version as soon as it's found.

Changed: each release has one file, KestrelOs(version).ipa, which needs one app ID. Fixed: the weekly automatic builds got build numbers too low for Software Update to notice.

## 4.6

1. New artwork for every Kestrel app icon, drawn for Kestrel OS.
2. The Dark icon style shows the new artwork on a deep version of each app's own colors.
3. Flat icon style, which keeps the look icons had before 4.6.
4. Kestrel Island opens into a card for new notifications: tap it to open the app, swipe it up to close it.

Fixed (not counted as features): Kestrel Island no longer shows a notification twice, covers window title bars, app title bars or the menu button of full-screen apps, or stays on top of Control Center. It closes by itself after a few seconds, and paused music leaves it.

## 4.5

1. Back up and import Kestrel settings from Settings > General, not only from Tinker.
2. Apps SourceBox installs from inside Kestrel now go straight back to the Home Screen and install, without a restart prompt.
3. Kestrel Store app.
4. Built-in source in Kestrel Store.
5. Add your own app sources (SideStore and AltStore format).
6. Remove sources.
7. Featured app banner.
8. App pages with description, version, size and what's new.
9. One-tap GET installs onto the Home Screen.
10. Search across all sources.
11. Pull to refresh sources.
12. Every Kestrel app has its own tinted glass backdrop and accent color.

## 4.4

1. Kestrel Island inside Kestrel OS: a black island at the top that shows music, charging and new notifications.
2. Tap Kestrel Island to open it; music gets play, pause, next and previous controls.
3. Hold Kestrel Island to open Control Center.
4. Tinker app: Kestrel's own tweak app.
5. Status bar custom text.
6. Status bar seconds.
7. Status bar date.
8. Hide battery percentage.
9. Hide the signal icon.
10. Island on or off in Kestrel and in apps, from Tinker.
11. Back up Kestrel settings to a file.
12. Restore Kestrel settings from a backup file.
13. .tendies wallpaper import reachable from Tinker.
14. Page-turn effects on the Home Screen: Cube.
15. Fade.
16. Shrink.
17. Spin.
18. Tilt.
19. Wave.
20. Scatter.
21. Flip.
22. Zoom Out.
23. Card Stack.
24. zContainer's settings pages now live inside Kestrel Settings (Apps Engine), not in a separate screen.
25. Settings sidebar grouped into sections.

## 4.3.1

1. Weekly automatic update build that brings in zContainer's newest code and releases only if the build works.
2. Software Update in Settings: check for the newest version.
3. Download the update inside Kestrel OS and install it with SideStore.
4. Start an update build from Settings (with a token that allows it).
5. GitHub token kept in the Keychain.

## 4.3

1. Kestrel Island: a black pill at the top of running apps.
2. Tap Kestrel Island to close the app and go home.
3. Hold Kestrel Island to hide it until you close that app.
4. Kestrel Island switch in Settings > Multitasking & Gestures.
5. Toolbox app with 20 tools (each counted below).
6. Unit converter (8 kinds of units).
7. Tip and bill splitter.
8. QR code maker with share and save.
9. Code and text scanner with the camera.
10. Level.
11. Focus timer with breaks and a session count.
12. Habit tracker with streaks.
13. Countdowns to dates.
14. Dice roller.
15. Coin flip.
16. Random number picker.
17. Pick a random item from a list.
18. Text counts (characters, words, sentences, lines, reading time).
19. Text changes (uppercase, lowercase, title case, spaces, reverse, sort lines).
20. Color mixer with hex and RGB.
21. Device info (cores, memory, storage, battery, temperature, uptime).
22. Clipboard history (50 items).
23. Password maker.
24. On-screen ruler (cm and inches).
25. Morse code, with flashlight flashing.
26. Base64, URL and hex encode and decode.
27. Date calculator (days between, add days, age).
28. Lap counter.
29. Tally counter.
30. Lock screen passcode (6 digits).
31. Warm Screen filter.
32. Warm Screen schedule (only at night).
33. Grayscale filter.
34. Extra Dim.
35. Switch to hide the round button on the Home Screen.

## 4.2

1. Home bar line at the bottom of running apps: swipe up to go home.
2. Swipe up and hold on the home bar to open the app switcher.
3. Choice of home bar line, round button or nothing (Settings > Multitasking & Gestures).
4. Three-finger tap inside any app brings the round button back, whatever you picked.
5. One Settings app: the separate container Settings icon is gone from the dock.
6. Container & Advanced page in Kestrel Settings with all of zContainer's options.
7. Built-in JIT turns on: the module is found where the build puts it.
8. The JIT page names the step that failed and the reason when JIT can't turn on.
9. The JIT status line shows the real failure message.
10. Apps that a store running inside Kestrel OS (like SourceBox) installs are handed back to the Home Screen and installed there.
11. New flat icon design for every Kestrel app (one color, white glyph, no gloss or glow).
12. Light icon style (white tile, colored glyph).
13. Mono icon style.
14. Gradient icon style (the old look, if you liked it).
15. Five icon shapes: Rounded, Circle, Square, Soft Square, Leaf.
16. Kestrel Studio, Kestrel's own theming page (Settings > Kestrel Studio).
17. Import an icon pack from a folder of PNGs named by bundle ID.
18. Icon packs also match Kestrel app names (like Music.png).
19. Icon packs read theme folders with IconBundles inside and file names ending in -large, @2x or @3x.
20. Icon pack pictures replace installed apps' icons on the Home Screen.
21. Icon pack pictures replace Kestrel app icons too.
22. Change a single app's icon from any picture.
23. Reset a single app's icon.
24. Remove all custom icons at once.
25. Import fonts (.ttf, .otf, .ttc).
26. Pick an imported font for Kestrel's standard text.
27. Font size slider.
28. Live font preview.
29. Hide the names under Kestrel app icons.
30. Studio preview row shows your icon style, shape and pack together.

## 4.1

31. Taps reach buttons in Kestrel windows again (Settings and others).
32. Windows close from the red button, the window menu and Exposé.
33. The exit button fades instead of disappearing.
34. Exit Button control in Control Center.
35. Turn the exit button on in every app at once.
36. App Manager: list and search installed apps.
37. Change an app's bundle ID, with warnings.
38. Restore an app's original bundle ID.
39. Launch with JIT switch per app.
40. Exit button switch per app.
41. Export an app's data as a .zip to Files > Exports.
42. Clear an app's data, with a confirmation.
43. Built-in JIT page with step-by-step setup.
44. Import a pairing file.
45. Download JIT developer files in the app.
46. Live JIT status.
47. Works with LocalDevVPN.
48. 23 new wallpapers.
49. Mesh wallpaper style.
50. Rings wallpaper style.
51. Waves wallpaper style.
52. Aurora wallpaper style.
53. Dots wallpaper style.
54. Stripes wallpaper style.
55. Horizon wallpaper style.
56. Wallpaper maker with style and three colors.
57. Shuffle colors in the wallpaper maker.
58. Wallpaper from a picture in Files.
59. Kestrel wallpaper also sets the real Home Screen.
60. Set Home Screen to the current wallpaper with one tap.
61. Custom widget maker (small and wide).
62. Custom widget text, title and four fonts.
63. Custom widget time, date and battery.
64. Custom widget gradient, glass, photo or solid background.
65. Custom widget app shortcuts (up to four).
66. Edit Widget from the widget's menu.
67. Install .deb tweaks from Files.
68. Install .dylib tweaks from Files.
69. Tweak install from Settings > Apps & Signing.
70. Stores that hand apps to zContainer or LiveContainer find Kestrel OS.
71. English text on the tweak, module, JIT, update and Tendies screens.
72. Sound plays in Silent Mode for apps and games.
73. Sound switch in Settings > Sounds & Haptics.

## 4.0

74. Kestrel apps on the real Home Screen beside installed apps.
75. Folders, pages and dock on the Home Screen.
76. Jiggle editing.
77. Add Kestrel widgets in edit mode.
78. Clock widget.
79. World clock widget.
80. Calendar widget.
81. Weather widget.
82. Battery widget.
83. Music widget.
84. Reminders widget you can tick.
85. Notes widget.
86. Photos widget.
87. Screen Time widget.
88. Remove a Kestrel icon and put it back from Settings.
89. Notification badges on Kestrel icons.
90. Any certificate from the same team signs apps (Zeus optional).
91. SideStore certificate export steps.
92. Lock screen.
93. Lock screen clock fonts.
94. Lock screen clock colors.
95. Lock screen widgets.
96. Lock screen now playing.
97. Banners.
98. Notification Center.
99. Control Center.
100. Edit Control Center.
101. Brightness slider.
102. Flashlight.
103. Dark mode switch.
104. Focus modes.
105. Spotlight search.
106. Windowed apps on iPad.
107. Move and resize windows.
108. Flick windows to tile.
109. Full screen windows.
110. Minimize windows.
111. Exposé.
112. Menu bar.
113. Battery details with time to full.
114. Screen Time.
115. Photo wallpapers with parallax.
116. Accent colors.
117. Light, dark and automatic appearance.
118. Liquid Glass look choices.
119. Text size.
120. Bold text.
121. Reduce transparency.
122. Haptic taps.
123. Files app.
124. Photos app.
125. Camera app.
126. Music app.
127. Music AutoMix.
128. Music pins.
129. Glide browser.
130. Glide tabs.
131. Glide private tabs.
132. Glide reader.
133. Glide read aloud.
134. Notes app.
135. Notes Apple Pencil drawing.
136. Notes Markdown.
137. Reminders app with automatic sections.
138. Calendar app.
139. Clock: alarms with custom snooze.
140. Clock: timers.
141. Clock: stopwatch.
142. Clock: world clock.
143. Weather app.
144. Calculator: basic.
145. Calculator: scientific.
146. Calculator: graphing.
147. Maps app.
148. Translate app.
149. Kestrel Assist (on-device Apple Intelligence).
150. Image Studio (Image Playground).
151. Journal app.
152. Voice Memos app.
153. Preview: PDF markup.
154. Preview: document scanning.
155. Perch tweak store.
156. Perch Terminal.
157. Credits and licenses.
158. One-app-ID build (KestrelOS-1AppID.ipa).

Total so far: 234 features (158 through 4.2, 34 in 4.3, 5 in 4.3.1, 25 in 4.4 and 12 in 4.5; line 5 of 4.3 introduces the Toolbox and isn't counted on its own).
