import SwiftUI

/// Every app that lives inside Kestrel OS.
@available(iOS 26.0, *)
enum AppID: String, CaseIterable, Identifiable {
    case apps, perch, calculator, notes, clock, sketch, snake, tiles, weather, checklist, settings, about, credits

    var id: String { rawValue }

    var name: String {
        switch self {
        case .apps: return "Apps"
        case .perch: return "Perch"
        case .calculator: return "Calculator"
        case .notes: return "Notes"
        case .clock: return "Clock"
        case .sketch: return "Sketch"
        case .snake: return "Snake"
        case .tiles: return "Tiles"
        case .weather: return "Weather"
        case .checklist: return "Checklist"
        case .settings: return "Settings"
        case .about: return "System"
        case .credits: return "Credits"
        }
    }

    var symbol: String {
        switch self {
        case .apps: return "square.stack.3d.up.fill"
        case .perch: return "puzzlepiece.extension.fill"
        case .calculator: return "plus.forwardslash.minus"
        case .notes: return "note.text"
        case .clock: return "clock.fill"
        case .sketch: return "paintbrush.pointed.fill"
        case .snake: return "gamecontroller.fill"
        case .tiles: return "square.grid.2x2.fill"
        case .weather: return "cloud.sun.fill"
        case .checklist: return "checklist"
        case .settings: return "gearshape.fill"
        case .about: return "cpu.fill"
        case .credits: return "heart.text.square.fill"
        }
    }

    var colors: [Color] {
        switch self {
        case .apps: return [Color(red: 0.20, green: 0.85, blue: 0.95), Color(red: 0.20, green: 0.30, blue: 0.95)]
        case .perch: return [Color(red: 1.00, green: 0.62, blue: 0.25), Color(red: 0.55, green: 0.25, blue: 0.95)]
        case .calculator: return [Color(red: 0.25, green: 0.25, blue: 0.30), Color(red: 0.10, green: 0.10, blue: 0.13)]
        case .notes: return [Color(red: 1.00, green: 0.80, blue: 0.30), Color(red: 0.96, green: 0.55, blue: 0.15)]
        case .clock: return [Color(red: 0.30, green: 0.30, blue: 0.40), Color(red: 0.05, green: 0.05, blue: 0.10)]
        case .sketch: return [Color(red: 1.00, green: 0.45, blue: 0.55), Color(red: 0.70, green: 0.20, blue: 0.80)]
        case .snake: return [Color(red: 0.35, green: 0.85, blue: 0.45), Color(red: 0.05, green: 0.50, blue: 0.30)]
        case .tiles: return [Color(red: 0.98, green: 0.70, blue: 0.35), Color(red: 0.90, green: 0.35, blue: 0.20)]
        case .weather: return [Color(red: 0.35, green: 0.75, blue: 1.00), Color(red: 0.15, green: 0.40, blue: 0.90)]
        case .checklist: return [Color(red: 0.40, green: 0.90, blue: 0.85), Color(red: 0.10, green: 0.55, blue: 0.65)]
        case .settings: return [Color(red: 0.65, green: 0.65, blue: 0.72), Color(red: 0.35, green: 0.36, blue: 0.42)]
        case .about: return [Color(red: 0.55, green: 0.45, blue: 1.00), Color(red: 0.25, green: 0.15, blue: 0.70)]
        case .credits: return [Color(red: 1.00, green: 0.42, blue: 0.45), Color(red: 0.85, green: 0.15, blue: 0.35)]
        }
    }
}

/// When this run of the app started, for uptime and the pretend battery.
@available(iOS 26.0, *)
enum SystemClock {
    static let launchDate = Date()
}

/// The "kernel" of the fake OS: boot, lock and which app is open.
@available(iOS 26.0, *)
@MainActor
final class OSState: ObservableObject {
    @Published var isBooting = true
    @Published var isLocked = true
    @Published var openApp: AppID? = nil

    // Control Center and search
    @Published var showControlCenter = false
    @Published var showSearch = false
    @Published var brightness: Double = 1
    @Published var volume: Double = 0.6
    @Published var wifiOn = true
    @Published var bluetoothOn = true
    @Published var airplaneOn = false
    @Published var focusOn = false
    @Published var flashlightOn = false
    @Published var radioPlaying = false

    /// Where the tapped icon sat, so apps zoom open from it and close back into it.
    @Published var launchAnchor: UnitPoint = .center
    /// The whole screen's frame, to turn an icon's frame into a launch point.
    var screenFrame: CGRect = .zero

    private let appSpring = Animation.spring(response: 0.42, dampingFraction: 0.86)

    func boot() {
        isBooting = true
        openApp = nil
        showControlCenter = false
        showSearch = false
        isLocked = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            withAnimation(.easeInOut(duration: 0.6)) {
                self?.isBooting = false
            }
        }
    }

    func unlock() {
        withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) {
            isLocked = false
        }
    }

    func lock() {
        withAnimation(.easeInOut(duration: 0.35)) {
            openApp = nil
            showControlCenter = false
            showSearch = false
            isLocked = true
        }
    }

    func open(_ app: AppID, from iconFrame: CGRect? = nil) {
        // "Apps" is zContainer's real app desktop, not a pretend window.
        if app == .apps {
            withAnimation(appSpring) {
                showSearch = false
                showControlCenter = false
                openApp = nil
            }
            KestrelBridge.shared.openContainer()
            return
        }
        if let iconFrame, screenFrame.width > 0, screenFrame.height > 0 {
            let x = (iconFrame.midX - screenFrame.minX) / screenFrame.width
            let y = (iconFrame.midY - screenFrame.minY) / screenFrame.height
            launchAnchor = UnitPoint(x: min(max(x, 0), 1), y: min(max(y, 0), 1))
        } else {
            launchAnchor = .center
        }
        withAnimation(appSpring) {
            showSearch = false
            showControlCenter = false
            openApp = app
        }
    }

    func goHome() {
        withAnimation(appSpring) {
            showControlCenter = false
            openApp = nil
        }
    }

    func toggleControlCenter(_ show: Bool) {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            showControlCenter = show
        }
    }

    func toggleSearch(_ show: Bool) {
        withAnimation(.bouncy(duration: 0.4)) {
            showSearch = show
        }
    }
}

/// Keys for settings that every part of the OS reads.
@available(iOS 26.0, *)
enum SettingsKey {
    static let wallpaper = "os.wallpaper"
    static let accent = "os.accent"
    static let appearance = "os.appearance"
    static let use24h = "os.use24h"
    static let showLabels = "os.showLabels"
    static let deviceName = "os.deviceName"
    static let glassLook = "os.glassLook"
    static let iconStyle = "os.iconStyle"
    static let lockClock = "os.lockClock"

    static let all = [wallpaper, accent, appearance, use24h, showLabels, deviceName,
                      glassLook, iconStyle, lockClock,
                      "app.notes", "app.sketch", "app.snake.best", "app.tiles.best", "app.checklist", "app.weather.city"]
}
