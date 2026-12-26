import SwiftUI

/// Does what a control does, for Control Center and the Lock Screen.
@available(iOS 26.0, *)
@MainActor
enum KControlRunner {
    static func isOn(_ control: KControl) -> Bool {
        let d = UserDefaults.standard
        switch control {
        case .flashlight: return OSState.shared.flashlightOn
        case .darkMode: return d.integer(forKey: SettingsKey.appearance) == 2
        case .lowPower: return KBattery.shared.lowPower
        case .music: return KMusicPlayer.shared.isPlaying
        case .exitButton: return KExitButton.isOn
        case .liveWallpaper: return d.bool(forKey: KTheme.animatedKey)
        case .focus: return OSState.shared.focus != nil
        case .sleepSounds: return KLoopPlayer.shared.playing != nil
        default: return false
        }
    }

    /// The small line under a wide control's name.
    static func detail(_ control: KControl) -> String? {
        switch control {
        case .flashlight, .darkMode, .exitButton, .liveWallpaper: return isOn(control) ? "On" : "Off"
        case .lowPower: return "\(KBattery.shared.percent)%"
        case .music: return KMusicPlayer.shared.current?.title ?? "Not Playing"
        case .textSize: return KTextSize.names[min(max(UserDefaults.standard.object(forKey: SettingsKey.textSize) as? Int ?? 2, 0), KTextSize.names.count - 1)]
        case .screenTime: return KScreenTime.format(KScreenTime.total(on: .now))
        case .focus: return OSState.shared.focus?.name ?? "Off"
        case .alarm: return KAlarmStore.shared.nextAlarmText
        case .quickReminder: return "\(KReminderStore.shared.items.filter { !$0.done }.count) to do"
        case .sleepSounds: return KLoopPlayer.shared.playing ?? "Off"
        case .notificationCenter: return "\(KNotificationStore.shared.notes.count)"
        default: return nil
        }
    }

    static func run(_ control: KControl) {
        let os = OSState.shared
        let d = UserDefaults.standard
        KDevice.tap()
        switch control {
        case .flashlight: withAnimation(.snappy) { os.flashlightOn.toggle() }
        case .darkMode: withAnimation { d.set(d.integer(forKey: SettingsKey.appearance) == 2 ? 1 : 2, forKey: SettingsKey.appearance) }
        case .textSize:
            let now = d.object(forKey: SettingsKey.textSize) as? Int ?? 2
            d.set((now + 1) % KTextSize.names.count, forKey: SettingsKey.textSize)
        case .music: KMusicPlayer.shared.toggle()
        case .exitButton: KExitButton.isOn.toggle(); os.objectWillChange.send()
        case .liveWallpaper: withAnimation { d.set(!d.bool(forKey: KTheme.animatedKey), forKey: KTheme.animatedKey) }
        case .timer: open(.clock, "timer")
        case .stopwatch: open(.clock, "stopwatch")
        case .alarm: open(.clock, "alarm")
        case .calculator: open(.calculator)
        case .camera: open(.camera)
        case .quickNote: open(.notes, "new")
        case .quickReminder: open(.reminders, "new")
        case .voiceMemo: open(.memos, "record")
        case .translate: open(.translate)
        case .assistant: open(.assistant)
        case .screenTime: open(.settings, "screentime")
        case .lowPower: open(.settings, "battery")
        case .wallpaper: open(.settings, "wallpaper")
        case .themes: open(.settings, "themes")
        case .perch: open(.perch)
        case .files: open(.files)
        case .browser: open(.browser)
        case .toolbox: open(.toolbox)
        case .store: open(.store)
        case .colors: open(.settings, "colors")
        case .arcade: open(.arcade)
        case .sleepSounds:
            // Stops what plays, or opens the sounds to pick one.
            if KLoopPlayer.shared.playing != nil { KLoopPlayer.shared.stop() } else { open(.toolbox, "sleep") }
        case .nowPlaying: open(.music)
        case .focus: open(.settings, "focus")
        case .lock: os.lock()
        case .notificationCenter: os.toggleNotificationCenter(true)
        case .library: unlocked { os.toggleAppLibrary(true) }
        case .spotlight:
            os.toggleControlCenter(false)
            unlocked { os.toggleSearch(true) }
        case .windows:
            os.toggleControlCenter(false)
            unlocked { os.toggleExpose() }
        case .connectivity, .brightness, .volume: break
        }
    }

    private static func open(_ app: AppID, _ payload: String? = nil) {
        OSState.shared.toggleControlCenter(false)
        unlocked { OSState.shared.open(app, payload: payload, newWindow: payload != nil) }
    }

    /// From the Lock Screen, unlocks first. With a passcode set, that only
    /// shows the passcode pad: nothing opens until it is typed.
    private static func unlocked(_ action: () -> Void) {
        let os = OSState.shared
        if os.isLocked { os.unlock() }
        if !os.isLocked { action() }
    }
}
