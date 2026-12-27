import SwiftUI
import Combine

/// Every app that lives inside Kestrel OS.
@available(iOS 26.0, *)
enum AppID: String, CaseIterable, Identifiable, Codable {
    case apps, perch, settings, credits
    case files, photos, camera, music, browser, notes, calculator, clock
    case weather, reminders, calendar, journal, memos, maps, translate
    case assistant, studio, preview, toolbox, tinker, store, library, sign, arcade
    case terminal, code, drop, keys, pulse
    case casement

    var id: String { rawValue }

    var name: String {
        switch self {
        case .apps: return "Apps"
        case .perch: return "Perch"
        case .settings: return "Settings"
        case .credits: return "Credits"
        case .files: return "Files"
        case .photos: return "Photos"
        case .camera: return "Camera"
        case .music: return "Music"
        case .browser: return "Glide"
        case .notes: return "Notes"
        case .calculator: return "Calculator"
        case .clock: return "Clock"
        case .weather: return "Weather"
        case .reminders: return "Reminders"
        case .calendar: return "Calendar"
        case .journal: return "Journal"
        case .memos: return "Voice Memos"
        case .maps: return "Maps"
        case .translate: return "Translate"
        case .assistant: return "Kestrel Assist"
        case .studio: return "Image Studio"
        case .preview: return "Preview"
        case .toolbox: return "Toolbox"
        case .tinker: return "Tinker"
        case .store: return "Kestrel Store"
        case .library: return "App Library"
        case .sign: return "Kestrel Sign"
        case .arcade: return "Arcade"
        case .terminal: return "Terminal"
        case .casement: return "Casement Setup"
        case .code: return "Codepad"
        case .drop: return "Dropzone"
        case .keys: return "Keyring"
        case .pulse: return "Pulse"
        }
    }

    var symbol: String {
        switch self {
        case .apps: return "square.stack.3d.up.fill"
        case .perch: return "puzzlepiece.extension.fill"
        case .settings: return "gearshape.fill"
        case .credits: return "heart.text.square.fill"
        case .files: return "folder.fill"
        case .photos: return "photo.stack.fill"
        case .camera: return "camera.fill"
        case .music: return "music.note"
        case .browser: return "safari.fill"
        case .notes: return "note.text"
        case .calculator: return "plus.forwardslash.minus"
        case .clock: return "clock.fill"
        case .weather: return "cloud.sun.fill"
        case .reminders: return "checklist"
        case .calendar: return "calendar"
        case .journal: return "book.closed.fill"
        case .memos: return "waveform"
        case .maps: return "map.fill"
        case .translate: return "character.bubble.fill"
        case .assistant: return "sparkles"
        case .studio: return "paintpalette.fill"
        case .preview: return "doc.richtext.fill"
        case .toolbox: return "wrench.and.screwdriver.fill"
        case .tinker: return "slider.horizontal.3"
        case .store: return "bag.fill"
        case .library: return "square.grid.3x3.square"
        case .sign: return "signature"
        case .arcade: return "gamecontroller.fill"
        case .terminal: return "terminal.fill"
        case .casement: return "macwindow.on.rectangle"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .drop: return "wifi"
        case .keys: return "key.fill"
        case .pulse: return "waveform.path.ecg"
        }
    }

    var colors: [Color] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch self {
        case .apps: return [c(0.20, 0.85, 0.95), c(0.20, 0.30, 0.95)]
        case .perch: return [c(1.00, 0.62, 0.25), c(0.55, 0.25, 0.95)]
        case .settings: return [c(0.65, 0.65, 0.72), c(0.35, 0.36, 0.42)]
        case .credits: return [c(1.00, 0.42, 0.45), c(0.85, 0.15, 0.35)]
        case .files: return [c(0.35, 0.70, 1.00), c(0.10, 0.40, 0.90)]
        case .photos: return [c(1.00, 0.80, 0.30), c(0.95, 0.35, 0.55)]
        case .camera: return [c(0.45, 0.47, 0.52), c(0.15, 0.16, 0.20)]
        case .music: return [c(1.00, 0.35, 0.45), c(0.80, 0.10, 0.45)]
        case .browser: return [c(0.30, 0.80, 1.00), c(0.15, 0.45, 0.95)]
        case .notes: return [c(1.00, 0.88, 0.40), c(0.98, 0.70, 0.15)]
        case .calculator: return [c(0.30, 0.30, 0.34), c(0.98, 0.55, 0.10)]
        case .clock: return [c(0.18, 0.18, 0.22), c(0.05, 0.05, 0.07)]
        case .weather: return [c(0.35, 0.70, 1.00), c(0.15, 0.40, 0.85)]
        case .reminders: return [c(0.40, 0.75, 1.00), c(0.25, 0.45, 0.98)]
        case .calendar: return [c(1.00, 0.40, 0.35), c(0.90, 0.20, 0.25)]
        case .journal: return [c(0.75, 0.45, 1.00), c(0.95, 0.45, 0.70)]
        case .memos: return [c(0.95, 0.25, 0.30), c(0.30, 0.10, 0.12)]
        case .maps: return [c(0.40, 0.85, 0.50), c(0.15, 0.55, 0.80)]
        case .translate: return [c(0.20, 0.45, 0.98), c(0.10, 0.20, 0.55)]
        case .assistant: return [c(0.40, 0.55, 1.00), c(0.95, 0.40, 0.85)]
        case .studio: return [c(1.00, 0.55, 0.30), c(0.45, 0.30, 0.95)]
        case .preview: return [c(0.55, 0.80, 1.00), c(0.30, 0.50, 0.75)]
        case .toolbox: return [c(0.95, 0.60, 0.20), c(0.80, 0.35, 0.15)]
        case .tinker: return [c(0.35, 0.30, 0.90), c(0.15, 0.10, 0.45)]
        case .store: return [c(0.10, 0.55, 0.95), c(0.05, 0.30, 0.70)]
        case .library: return [c(0.30, 0.80, 0.72), c(0.10, 0.40, 0.55)]
        case .sign: return [c(0.16, 0.62, 0.45), c(0.06, 0.28, 0.42)]
        case .arcade: return [c(0.62, 0.36, 0.98), c(0.98, 0.36, 0.62)]
        case .terminal: return [c(0.20, 0.78, 0.55), c(0.07, 0.16, 0.24)]
        case .casement: return [c(0.98, 0.66, 0.30), c(0.10, 0.15, 0.26)]
        case .code: return [c(0.36, 0.52, 1.00), c(0.24, 0.16, 0.62)]
        case .drop: return [c(0.24, 0.82, 0.92), c(0.12, 0.42, 0.88)]
        case .keys: return [c(1.00, 0.78, 0.30), c(0.86, 0.42, 0.12)]
        case .pulse: return [c(1.00, 0.42, 0.52), c(0.52, 0.12, 0.42)]
        }
    }

    /// The App Library folder each app is filed under.
    var category: String {
        switch self {
        case .apps, .perch, .credits, .tinker, .store, .library, .sign, .terminal, .casement: return "Containers"
        case .settings, .clock, .calculator, .translate, .files, .toolbox, .drop, .keys, .pulse: return "Utilities"
        case .notes, .reminders, .calendar, .journal, .preview, .code: return "Productivity"
        case .photos, .camera, .studio, .memos: return "Creativity"
        case .music, .browser, .maps, .weather, .arcade: return "Information & Entertainment"
        case .assistant: return "Intelligence"
        }
    }

    /// Apps that can have more than one window at a time.
    var allowsManyWindows: Bool {
        switch self {
        case .camera, .apps, .library, .terminal, .drop, .keys, .pulse, .casement: return false
        default: return true
        }
    }
}

/// When this run of the app started, for uptime.
@available(iOS 26.0, *)
enum SystemClock {
    static let launchDate = Date()
}

/// One app window. On iPad with windowing on, windows float and can be moved,
/// resized, tiled and minimized; otherwise the front window fills the screen.
@available(iOS 26.0, *)
struct KWindow: Identifiable, Equatable {
    let id: UUID
    var app: AppID
    /// Extra information for the app, like a file to open or a web app's address.
    var payload: String?
    var frame: CGRect
    var minimized = false
    var fullScreen = false

    init(app: AppID, payload: String? = nil, frame: CGRect) {
        self.id = UUID()
        self.app = app
        self.payload = payload
        self.frame = frame
    }
}

/// Ways to tile a window, like the iPadOS 26 window menu.
@available(iOS 26.0, *)
enum KTile: String, CaseIterable, Identifiable {
    case left, right, top, bottom, topLeft, topRight, bottomLeft, bottomRight
    case leftThird, centerThird, rightThird, center

    var id: String { rawValue }

    var name: String {
        switch self {
        case .left: return "Left Half"
        case .right: return "Right Half"
        case .top: return "Top Half"
        case .bottom: return "Bottom Half"
        case .topLeft: return "Top Left Quarter"
        case .topRight: return "Top Right Quarter"
        case .bottomLeft: return "Bottom Left Quarter"
        case .bottomRight: return "Bottom Right Quarter"
        case .leftThird: return "Left Third"
        case .centerThird: return "Middle Third"
        case .rightThird: return "Right Third"
        case .center: return "Center"
        }
    }

    var symbol: String {
        switch self {
        case .left: return "rectangle.lefthalf.filled"
        case .right: return "rectangle.righthalf.filled"
        case .top: return "rectangle.tophalf.filled"
        case .bottom: return "rectangle.bottomhalf.filled"
        case .topLeft, .topRight, .bottomLeft, .bottomRight: return "rectangle.split.2x2"
        case .leftThird, .centerThird, .rightThird: return "rectangle.split.3x1"
        case .center: return "rectangle.center.inset.filled"
        }
    }

    func frame(in area: CGRect) -> CGRect {
        let g: CGFloat = 6
        let w = area.width, h = area.height, x = area.minX, y = area.minY
        switch self {
        case .left: return CGRect(x: x, y: y, width: w / 2 - g / 2, height: h)
        case .right: return CGRect(x: x + w / 2 + g / 2, y: y, width: w / 2 - g / 2, height: h)
        case .top: return CGRect(x: x, y: y, width: w, height: h / 2 - g / 2)
        case .bottom: return CGRect(x: x, y: y + h / 2 + g / 2, width: w, height: h / 2 - g / 2)
        case .topLeft: return CGRect(x: x, y: y, width: w / 2 - g / 2, height: h / 2 - g / 2)
        case .topRight: return CGRect(x: x + w / 2 + g / 2, y: y, width: w / 2 - g / 2, height: h / 2 - g / 2)
        case .bottomLeft: return CGRect(x: x, y: y + h / 2 + g / 2, width: w / 2 - g / 2, height: h / 2 - g / 2)
        case .bottomRight: return CGRect(x: x + w / 2 + g / 2, y: y + h / 2 + g / 2, width: w / 2 - g / 2, height: h / 2 - g / 2)
        case .leftThird: return CGRect(x: x, y: y, width: w / 3 - g, height: h)
        case .centerThird: return CGRect(x: x + w / 3, y: y, width: w / 3 - g, height: h)
        case .rightThird: return CGRect(x: x + 2 * w / 3, y: y, width: w / 3, height: h)
        case .center: return CGRect(x: x + w * 0.15, y: y + h * 0.08, width: w * 0.7, height: h * 0.84)
        }
    }
}

/// Focus modes. A Focus quiets banners and shows its symbol in the status bar.
@available(iOS 26.0, *)
enum KFocus: String, CaseIterable, Identifiable, Codable {
    case doNotDisturb, personal, work, sleep, reading, gaming

    var id: String { rawValue }

    var name: String {
        switch self {
        case .doNotDisturb: return "Do Not Disturb"
        case .personal: return "Personal"
        case .work: return "Work"
        case .sleep: return "Sleep"
        case .reading: return "Reading"
        case .gaming: return "Gaming"
        }
    }

    var symbol: String {
        switch self {
        case .doNotDisturb: return "moon.fill"
        case .personal: return "person.fill"
        case .work: return "briefcase.fill"
        case .sleep: return "bed.double.fill"
        case .reading: return "book.fill"
        case .gaming: return "gamecontroller.fill"
        }
    }

    var color: Color {
        switch self {
        case .doNotDisturb: return .indigo
        case .personal: return .purple
        case .work: return .teal
        case .sleep: return .mint
        case .reading: return .orange
        case .gaming: return .blue
        }
    }
}

/// The "kernel" of Kestrel OS: boot, lock, windows, Focus and Screen Time.
@available(iOS 26.0, *)
@MainActor
final class OSState: ObservableObject {
    static let shared = OSState()

    @Published var isBooting = true
    @Published var isLocked = true
    /// Kestrel OS 4.3: the passcode pad shows over the lock screen.
    @Published var askingPasscode = false
    var passcodeAccepted = false

    // Windows, in stacking order: the last one is in front.
    @Published var windows: [KWindow] = []
    @Published var showExpose = false

    // Overlays
    @Published var showControlCenter = false
    /// Opens Control Center ready to edit, from Settings.
    var editControlCenter = false
    @Published var showNotificationCenter = false
    @Published var showSearch = false
    @Published var showAppLibrary = false
    @Published var editingHome = false
    @Published var customizingLock = false

    // Control Center state
    @Published var brightness: Double = 1 {
        didSet { KDevice.setBrightness(brightness) }
    }
    @Published var wifiOn = true
    @Published var bluetoothOn = true
    @Published var airplaneOn = false
    @Published var flashlightOn = false {
        didSet { KDevice.setTorch(flashlightOn) }
    }
    @Published var lowPowerOn = false

    /// The Focus that is on, if any. Kept between launches.
    @Published var focus: KFocus? {
        didSet { UserDefaults.standard.set(focus?.rawValue, forKey: SettingsKey.focus) }
    }

    var focusOn: Bool { focus != nil }

    /// Where the tapped icon sat, so apps zoom open from it and close back into it.
    @Published var launchAnchor: UnitPoint = .center
    /// The whole screen's frame.
    var screenFrame: CGRect = .zero
    /// The safe area above it, which the island and full-screen apps fit into.
    @Published var safeTop: Double = 0
    /// The area windows can use (below the menu bar, above the dock).
    var desktopFrame: CGRect = .zero

    private let appSpring = Animation.spring(response: 0.42, dampingFraction: 0.86)
    private var usageTimer: Timer?

    private init() {
        if let raw = UserDefaults.standard.string(forKey: SettingsKey.focus) {
            focus = KFocus(rawValue: raw)
        }
        brightness = KDevice.currentBrightness()
        usageTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.recordUsage(seconds: 10) }
        }
    }

    // MARK: Boot and lock

    func boot() {
        isBooting = true
        windows = []
        closeOverlays()
        isLocked = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            withAnimation(.easeInOut(duration: 0.6)) {
                self?.isBooting = false
            }
        }
    }

    func unlock() {
        if KPasscode.isSet && !passcodeAccepted {
            withAnimation(.snappy) { askingPasscode = true }
            return
        }
        passcodeAccepted = false
        askingPasscode = false
        withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) {
            isLocked = false
            customizingLock = false
        }
    }

    func lock() {
        withAnimation(.easeInOut(duration: 0.35)) {
            closeOverlays()
            isLocked = true
        }
    }

    func closeOverlays() {
        showControlCenter = false
        showNotificationCenter = false
        showSearch = false
        showExpose = false
        showAppLibrary = false
        editingHome = false
    }

    // MARK: Windows

    /// True when windows float (iPad with windowing on).
    var usesWindows: Bool {
        (UserDefaults.standard.object(forKey: SettingsKey.windowing) as? Bool ?? true)
            && screenFrame.width >= 700
    }

    var visibleWindows: [KWindow] { windows.filter { !$0.minimized } }
    var minimizedWindows: [KWindow] { windows.filter { $0.minimized } }
    var frontWindow: KWindow? { visibleWindows.last }

    /// The app in front, for Screen Time and the menu bar.
    var openApp: AppID? { frontWindow?.app }

    func open(_ app: AppID, payload: String? = nil, from iconFrame: CGRect? = nil, newWindow: Bool = false) {
        // "Apps" is zContainer's real app desktop, not a Kestrel window.
        if app == .apps {
            withAnimation(appSpring) { closeOverlays() }
            KestrelBridge.shared.openContainer()
            return
        }
        // The App Library covers the Home Screen; it isn't a window.
        if app == .library {
            toggleAppLibrary(true)
            return
        }
        if let iconFrame, screenFrame.width > 0, screenFrame.height > 0 {
            let x = (iconFrame.midX - screenFrame.minX) / screenFrame.width
            let y = (iconFrame.midY - screenFrame.minY) / screenFrame.height
            launchAnchor = UnitPoint(x: min(max(x, 0), 1), y: min(max(y, 0), 1))
        } else {
            launchAnchor = .center
        }
        KRecents.shared.note(app)
        withAnimation(appSpring) {
            closeOverlays()
            // Reuse the app's window unless a new one was asked for.
            if !newWindow || !app.allowsManyWindows,
               let index = windows.lastIndex(where: { $0.app == app && (payload == nil || $0.payload == payload) }) {
                var window = windows.remove(at: index)
                window.minimized = false
                windows.append(window)
                return
            }
            windows.append(KWindow(app: app, payload: payload, frame: nextWindowFrame()))
        }
    }

    private func nextWindowFrame() -> CGRect {
        let area = desktopFrame.width > 0 ? desktopFrame : CGRect(x: 0, y: 40, width: 1000, height: 700)
        var size = CGSize(width: area.width * 0.62, height: area.height * 0.8)
        if let saved = UserDefaults.standard.string(forKey: SettingsKey.lastWindowSize) {
            let s = NSCoder.cgSize(for: saved)
            if s.width > 0 && s.height > 0 { size = s }
        }
        size.width = min(max(size.width, 360), area.width)
        size.height = min(max(size.height, 320), area.height)
        let step = CGFloat(visibleWindows.count % 6) * 28
        let x = area.minX + (area.width - size.width) / 2 - 60 + step
        let y = area.minY + (area.height - size.height) / 2 - 20 + step
        return CGRect(x: max(area.minX, x), y: max(area.minY, y), width: size.width, height: size.height)
    }

    func focusWindow(_ id: UUID) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        if index == windows.count - 1 && !windows[index].minimized { return }
        var window = windows.remove(at: index)
        window.minimized = false
        windows.append(window)
        KRecents.shared.note(window.app)
    }

    func close(_ id: UUID) {
        withAnimation(appSpring) {
            windows.removeAll { $0.id == id }
        }
    }

    func quit(_ app: AppID) {
        withAnimation(appSpring) {
            windows.removeAll { $0.app == app }
        }
    }

    func minimize(_ id: UUID) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(appSpring) { windows[index].minimized = true }
    }

    func minimizeAll() {
        withAnimation(appSpring) {
            for i in windows.indices { windows[i].minimized = true }
        }
    }

    func toggleFullScreen(_ id: UUID) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(appSpring) { windows[index].fullScreen.toggle() }
    }

    func tile(_ id: UUID, _ tile: KTile) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        let area = desktopFrame
        withAnimation(appSpring) {
            windows[index].fullScreen = false
            windows[index].minimized = false
            windows[index].frame = tile.frame(in: area)
        }
        focusWindow(id)
    }

    func setFrame(_ id: UUID, _ frame: CGRect, remember: Bool = false) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        windows[index].frame = frame
        if remember {
            UserDefaults.standard.set(NSCoder.string(for: frame.size), forKey: SettingsKey.lastWindowSize)
        }
    }

    /// Swipe up from the bottom: windows step aside so you see the home screen.
    func goHome() {
        withAnimation(appSpring) {
            closeOverlays()
            if usesWindows {
                for i in windows.indices { windows[i].minimized = true }
            } else if let front = frontWindow, let index = windows.firstIndex(of: front) {
                windows[index].minimized = true
            }
        }
    }

    /// Brings up the app used before the front one (swipe along the home bar).
    func switchToPrevious() {
        guard windows.count > 1 else { return }
        let previous = windows[windows.count - 2]
        withAnimation(appSpring) { focusWindow(previous.id) }
    }

    // MARK: Overlays

    func toggleControlCenter(_ show: Bool) {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            showNotificationCenter = false
            showControlCenter = show
        }
    }

    func toggleNotificationCenter(_ show: Bool) {
        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
            showControlCenter = false
            showNotificationCenter = show
        }
    }

    func toggleSearch(_ show: Bool) {
        withAnimation(.bouncy(duration: 0.4)) {
            showSearch = show
        }
    }

    func toggleExpose() {
        withAnimation(.spring(response: 0.46, dampingFraction: 0.84)) {
            showExpose.toggle()
        }
    }

    func toggleAppLibrary(_ show: Bool) {
        withAnimation(.spring(response: 0.44, dampingFraction: 0.88)) {
            if show { closeOverlays() }
            showAppLibrary = show
        }
    }

    // MARK: Exposé

    /// The windows in the order Exposé shows them, the front one first.
    var exposeWindows: [KWindow] { visibleWindows.reversed() + minimizedWindows.reversed() }

    /// The part of the screen Exposé puts windows in, above its buttons.
    var exposeArea: CGRect {
        CGRect(x: 0, y: 24, width: screenFrame.width, height: max(200, screenFrame.height - 120))
    }

    /// Where a window sits when nothing is dragging it.
    func frame(of window: KWindow) -> CGRect {
        if !usesWindows {
            return screenFrame.isEmpty ? CGRect(x: 0, y: 0, width: 1000, height: 800) : CGRect(origin: .zero, size: screenFrame.size)
        }
        return window.fullScreen ? desktopFrame : window.frame
    }

    /// Lays every window out side by side, none over another.
    func tileAll() {
        let slots = KExposeLayout.slots(count: windows.count, in: desktopFrame)
        withAnimation(appSpring) {
            for (index, slot) in zip(windows.indices, slots) {
                windows[index].minimized = false
                windows[index].fullScreen = false
                windows[index].frame = CGRect(x: slot.minX, y: slot.minY, width: max(340, slot.width), height: max(300, slot.height))
            }
        }
    }

    // MARK: Screen Time

    private func recordUsage(seconds: Int) {
        guard !isLocked, !isBooting, !KestrelBridge.shared.showContainer else { return }
        KScreenTime.add(seconds: seconds, to: frontWindow?.app.rawValue ?? "home")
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
    static let focus = "os.focus"
    static let windowing = "os.windowing"
    static let lastWindowSize = "os.lastWindowSize"
    static let largeIcons = "os.largeIcons"
    static let parallax = "os.parallax"
    static let lockFont = "os.lockFont"
    static let lockColor = "os.lockColor"
    static let lockWidgets = "os.lockWidgets"
    static let lockClockTop = "os.lockClockTop"
    static let boldText = "os.boldText"
    static let textSize = "os.textSize"
    static let reduceMotion = "os.reduceMotion"
    static let reduceTransparency = "os.reduceTransparency"
    static let haptics = "os.haptics"
    static let banners = "os.banners"
    static let showRecentsInDock = "os.showRecentsInDock"
    static let searchEngine = "os.searchEngine"
    static let menuBar = "os.menuBar"

    static let all = [wallpaper, accent, appearance, use24h, showLabels, deviceName,
                      glassLook, iconStyle, lockClock, focus, windowing, lastWindowSize,
                      largeIcons, parallax, lockFont, lockColor, lockWidgets, lockClockTop,
                      boldText, textSize, reduceMotion, reduceTransparency, haptics, banners,
                      showRecentsInDock, searchEngine, menuBar,
                      "app.weather.city", "os.homeLayout", "os.controlCenter", "os.recents"]
}

/// Recently used apps, for the dock and Spotlight suggestions.
@available(iOS 26.0, *)
@MainActor
final class KRecents: ObservableObject {
    static let shared = KRecents()
    @Published private(set) var apps: [AppID] = []
    private let key = "os.recents"

    private init() {
        let raw = UserDefaults.standard.stringArray(forKey: key) ?? []
        apps = raw.compactMap { AppID(rawValue: $0) }
    }

    func note(_ app: AppID) {
        guard app != .apps else { return }
        var list = apps
        list.removeAll { $0 == app }
        list.insert(app, at: 0)
        apps = Array(list.prefix(8))
        UserDefaults.standard.set(apps.map { $0.rawValue }, forKey: key)
    }
}

/// Time spent in each app per day, kept on this device.
@available(iOS 26.0, *)
enum KScreenTime {
    static func dayKey(for date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return "screentime." + f.string(from: date)
    }

    static func add(seconds: Int, to app: String) {
        let k = dayKey(for: Date())
        var day = UserDefaults.standard.dictionary(forKey: k) as? [String: Int] ?? [:]
        day[app, default: 0] += seconds
        UserDefaults.standard.set(day, forKey: k)
    }

    /// Seconds per app on a day.
    static func usage(on date: Date) -> [String: Int] {
        UserDefaults.standard.dictionary(forKey: dayKey(for: date)) as? [String: Int] ?? [:]
    }

    static func total(on date: Date) -> Int {
        usage(on: date).values.reduce(0, +)
    }

    static func format(_ seconds: Int) -> String {
        let minutes = seconds / 60
        if minutes < 1 { return "\(seconds)s" }
        if minutes < 60 { return "\(minutes)m" }
        return "\(minutes / 60)h \(minutes % 60)m"
    }

    static func displayName(_ key: String) -> String {
        if key == "home" { return "Home Screen" }
        return AppID(rawValue: key)?.name ?? key
    }
}
