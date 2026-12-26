# iOS 26 and iPadOS 26 features in Kestrel OS

Sources: Apple's "All New Features" lists for iOS 26 and iPadOS 26 (September 2025) and Apple Newsroom. Kestrel OS is an app with its own original design. It uses no Apple system files, code, icons, wallpapers or sounds. SF Symbols and SwiftUI's Liquid Glass come from the iOS SDK, as in any app.

Legend: **Done** is in Kestrel OS 4.0. **Partly** is a close version inside Kestrel. **Can't** is something iOS doesn't let an app do, with the reason.

## Design and Home Screen

| Feature | Kestrel OS | Notes |
|---|---|---|
| Liquid Glass everywhere, glass controls | Done | Real iOS 26 `glassEffect`, `GlassEffectContainer`, glass buttons |
| Clear, tinted and dark icon looks | Done | Settings > Home Screen > Kestrel icon style |
| Folders, jiggle editing, pages, dock with recents | Done | zContainer's Home Screen is the real home screen |
| Widgets | Done | 10 Kestrel widgets in two sizes; reminders tick off on the widget |
| Spotlight | Done | Apps, actions, notes, reminders, files, math, web |
| Change the real iPhone/iPad home screen or icons | Can't | Only iOS draws its own home screen |

## Lock Screen

| Feature | Kestrel OS | Notes |
|---|---|---|
| Glass clock that grows and shrinks (adaptive time) | Done | Grows when there are no notifications or music |
| Clock fonts and colors, lock screen widgets | Done | Press and hold the clock |
| Animated album art | Partly | Now Playing card with moving artwork |
| Photo wallpaper with depth/parallax | Partly | Photo wallpapers move with the device; no 3D spatial scenes |
| Replace the real iOS lock screen | Can't | Kestrel's lock screen shows only inside the app |

## Notifications, Control Center, Focus

| Feature | Kestrel OS | Notes |
|---|---|---|
| Notification Center, banners, badges, Clear All | Done | Top left corner |
| Customizable Control Center | Done | Top right corner; add, remove and reorder controls |
| Brightness, flashlight | Done | Real screen brightness and real torch |
| Wi-Fi, Bluetooth, Airplane toggles | Partly | Change only Kestrel's icons; apps can't switch radios |
| Focus modes | Done | Quiet banners, status bar symbol |
| Low Power Mode | Partly | Shown; only the Settings app can change it |

## Windowing and multitasking (iPadOS 26)

| Feature | Kestrel OS | Notes |
|---|---|---|
| Resizable windows, place anywhere, remember size | Done | Kestrel apps |
| Close, minimize, full screen, tiling menu | Done | Halves, quarters, thirds, center |
| Flick to tile, flick up for full screen, flick down to minimize | Done | |
| Exposé, minimize all, peek at home | Done | |
| Menu bar | Done | Kestrel, app, Window and Go menus |
| Windows for iOS apps you run | Partly | zContainer's own window mode, with its extensions |

## Apps

| Feature | Kestrel OS | Notes |
|---|---|---|
| Files: list view, collapsible folders, folder colors and emoji, Open With | Done | Kestrel Files (its own storage) |
| Photos: Library and Collections, tile sizes | Done | Plus edits, filters, depth effect |
| Camera: mode wheel, photo, video, square | Done | Real camera |
| Music: AutoMix, pins, lock screen controls | Done | Plays songs you import |
| Safari-style browser: floating glass bar, tabs, private tabs | Done | Glide |
| Accessibility Reader (reading mode and read aloud) | Done | In Glide |
| Notes: Markdown import and export, drawing | Done | Apple Pencil with PencilKit |
| Reminders: auto sections, quick reminders | Done | Plus real notifications |
| Clock: custom snooze 1 to 15 minutes | Done | Alarms ring as real notifications |
| Calculator: graphing | Partly | 2D graphs with ranges; no 3D |
| Journal: several journals, insights, drawings | Done | No map view |
| Preview: PDF markup, scanning, export | Done | |
| Live Translation (text) | Done | Apple's Translation framework, on device |
| Apple Intelligence chat | Done | Foundation Models, on device (needs Apple Intelligence on) |
| Image Playground / Genmoji-style art | Done | Image Studio uses Apple's Image Playground sheet |
| Maps: search, routes | Done | MapKit |
| Weather | Partly | Made-up cities and data |
| Screen Time, battery charts, time to full | Done | Counts Kestrel's own apps |

## What an app can't do

| iOS 26 feature | Why not |
|---|---|
| Phone calls, call screening, Hold Assist, Live Translation in calls | No app can place or answer real calls |
| Messages: real iMessage, polls, backgrounds, spam filtering | Apps can't read or send iMessages |
| FaceTime | Apps can't start FaceTime calls inside themselves |
| Wallet, Apple Pay, boarding passes | Need Apple's secure systems |
| Real system settings (Wi-Fi, Bluetooth, Low Power, keyboard, Face ID) | iOS keeps them to the Settings app |
| CarPlay, AirPods camera remote, Camera Control button | Hardware and system only |
| Apple Games app, Game Overlay | System only |
| Visual Intelligence on the whole screen, screenshots | Apps can't see other apps' screens |
| Running real iOS system apps or files inside the app | Apple's apps and system files can't be copied in, and doing so would break their license |
| A real jailbreak, SpringBoard tweaks | Need a jailbroken device |
