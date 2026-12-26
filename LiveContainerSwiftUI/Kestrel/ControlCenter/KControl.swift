import SwiftUI

/// The controls you can add to Control Center.
@available(iOS 26.0, *)
enum KControl: String, CaseIterable, Identifiable, Codable {
    case flashlight, darkMode, timer, stopwatch, alarm, calculator, camera
    case quickNote, quickReminder, voiceMemo, translate, assistant, screenTime
    case lowPower, lock, spotlight, windows, perch, textSize, wallpaper, music
    case exitButton
    // Kestrel OS 4.8
    case library, themes, liveWallpaper, notificationCenter, files, browser, toolbox, store
    // Kestrel OS 5.0
    case colors, arcade, sleepSounds
    // The bigger pieces, which can be moved and removed like any control.
    case connectivity, nowPlaying, brightness, volume, focus

    var id: String { rawValue }

    var name: String {
        switch self {
        case .flashlight: return "Flashlight"
        case .darkMode: return "Dark Mode"
        case .timer: return "Timer"
        case .stopwatch: return "Stopwatch"
        case .alarm: return "Alarm"
        case .calculator: return "Calculator"
        case .camera: return "Camera"
        case .quickNote: return "Quick Note"
        case .quickReminder: return "Quick Reminder"
        case .voiceMemo: return "Voice Memo"
        case .translate: return "Translate"
        case .assistant: return "Kestrel Assist"
        case .screenTime: return "Screen Time"
        case .lowPower: return "Battery"
        case .lock: return "Lock Screen"
        case .spotlight: return "Spotlight"
        case .windows: return "Show All Windows"
        case .perch: return "Perch"
        case .textSize: return "Text Size"
        case .wallpaper: return "Wallpaper"
        case .music: return "Music"
        case .exitButton: return "Exit Button"
        case .library: return "App Library"
        case .themes: return "Themes"
        case .liveWallpaper: return "Animated Wallpaper"
        case .notificationCenter: return "Notifications"
        case .files: return "Files"
        case .browser: return "Glide"
        case .toolbox: return "Toolbox"
        case .store: return "Kestrel Store"
        case .colors: return "Colors"
        case .arcade: return "Arcade"
        case .sleepSounds: return "Sleep Sounds"
        case .connectivity: return "Status Icons"
        case .nowPlaying: return "Now Playing"
        case .brightness: return "Brightness"
        case .volume: return "Volume"
        case .focus: return "Focus"
        }
    }

    var symbol: String {
        switch self {
        case .flashlight: return "flashlight.on.fill"
        case .darkMode: return "circle.lefthalf.filled"
        case .timer: return "timer"
        case .stopwatch: return "stopwatch.fill"
        case .alarm: return "alarm.fill"
        case .calculator: return "plus.forwardslash.minus"
        case .camera: return "camera.fill"
        case .quickNote: return "note.text.badge.plus"
        case .quickReminder: return "checklist.unchecked"
        case .voiceMemo: return "waveform"
        case .translate: return "character.bubble.fill"
        case .assistant: return "sparkles"
        case .screenTime: return "hourglass"
        case .lowPower: return "battery.50percent"
        case .lock: return "lock.fill"
        case .spotlight: return "magnifyingglass"
        case .windows: return "rectangle.3.group"
        case .perch: return "puzzlepiece.extension.fill"
        case .textSize: return "textformat.size"
        case .wallpaper: return "photo.on.rectangle"
        case .music: return "music.note"
        case .exitButton: return "circle.circle"
        case .library: return "square.grid.3x3.square"
        case .themes: return "paintpalette.fill"
        case .liveWallpaper: return "sparkles.rectangle.stack.fill"
        case .notificationCenter: return "bell.fill"
        case .files: return "folder.fill"
        case .browser: return "safari.fill"
        case .toolbox: return "wrench.and.screwdriver.fill"
        case .store: return "bag.fill"
        case .colors: return "swatchpalette.fill"
        case .arcade: return "gamecontroller.fill"
        case .sleepSounds: return "moon.zzz.fill"
        case .connectivity: return "antenna.radiowaves.left.and.right"
        case .nowPlaying: return "play.square.stack.fill"
        case .brightness: return "sun.max.fill"
        case .volume: return "speaker.wave.2.fill"
        case .focus: return "moon.fill"
        }
    }

    /// The sizes it comes in, its usual one first.
    var sizes: [KTileSize] {
        switch self {
        case .connectivity: return [.large]
        case .nowPlaying: return [.large, .wide, .full]
        case .brightness, .volume: return [.tall]
        case .focus: return [.wide, .small]
        default: return [.small, .wide]
        }
    }
}

/// How much of Control Center's four columns a control takes.
@available(iOS 26.0, *)
enum KTileSize: String, Codable {
    case small, wide, tall, large, full

    var columns: Int {
        switch self {
        case .small, .tall: 1
        case .wide, .large: 2
        case .full: 4
        }
    }

    var rows: Int {
        switch self {
        case .small, .wide: 1
        case .tall, .large, .full: 2
        }
    }
}
