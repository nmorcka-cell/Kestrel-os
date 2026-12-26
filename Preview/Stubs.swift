import SwiftUI
final class KestrelBridge { static let shared = KestrelBridge(); var setHomeWallpaper: ((Data) -> Bool)?; var installIPAs: (([URL]) -> Void)?; var showContainer = false; func openContainer() {}; var restoreHomeIcon: ((String) -> Void)? }
enum KestrelHomeApps { static let ids = ["files","music"]; static var hidden: Set<String> = []; static var isEnabled = true }
struct CreditsApp: View { var body: some View { Text("Credits") } }
struct KestrelLogo: View { let size: CGFloat; var body: some View { Image(systemName: "bird.fill").resizable().scaledToFit().padding(size*0.2).frame(width: size, height: size).foregroundStyle(.white).background(.indigo.gradient, in: .rect(cornerRadius: size*0.23)) } }
enum KUpdater { static let currentVersion = "4.9" }
struct KTinkerRestore: View { var body: some View { EmptyView() } }
struct KSoundSection: View { var body: some View { EmptyView() } }
struct KSignSettingsSection: View { static let usesZeus = false; var body: some View { EmptyView() } }
struct PerchLocalInstallButton: View { var body: some View { EmptyView() } }
struct KAppManagerPage: View { var body: some View { EmptyView() } }
struct KJITPage: View { var body: some View { EmptyView() } }
struct KStudioPage: View { var body: some View { EmptyView() } }
struct KSoftwareUpdatePage: View { var body: some View { EmptyView() } }
enum SettingsPage { case general, appearance, wallpaper, animation, apps, advanced, zeus }
struct SettingsPageView: View { let page: SettingsPage; var body: some View { EmptyView() } }
final class FakeModel: ObservableObject {}
enum DataManager { struct S { let model = FakeModel() }; static let shared = S() }
@available(iOS 26.0, *) extension AppID {
    @ViewBuilder var content: some View {
        switch self {
        case .settings: SettingsApp()
        case .weather: WeatherApp()
        case .clock: KClockApp()
        case .reminders: KRemindersApp()
        case .calendar: KCalendarApp()
        case .music: KMusicApp()
        case .toolbox: KToolboxApp()
        case .journal: KJournalApp()
        case .memos: KMemosApp()
        default: Text(name)
        }
    }
}
@available(iOS 26.0, *) @main struct PreviewApp: App {
    let screen = ProcessInfo.processInfo.environment["KSCREEN"] ?? "weather"
    @StateObject var os = OSState.shared
    init() {
        UserDefaults.standard.set(0, forKey: "app.weather.city")
        if let c = ProcessInfo.processInfo.environment["KCITY"], let n = Int(c) { UserDefaults.standard.set(n, forKey: "app.weather.city") }
        let r = KReminderStore.shared
        if r.items.isEmpty { r.lists = ["Reminders", "School"]; r.items = [KReminder(title: "Buy milk and eggs", due: .now), KReminder(title: "Finish essay", list: "School", due: .now, flagged: true), KReminder(title: "Call grandma", due: .now.addingTimeInterval(90000)), KReminder(title: "Clean room")] }
        let e = KEventStore.shared
        if e.events.isEmpty { e.events = [KEvent(title: "Soccer practice", start: .now, end: .now.addingTimeInterval(3600), colorIndex: 3), KEvent(title: "Movie night", start: .now.addingTimeInterval(7200), end: .now.addingTimeInterval(10800), colorIndex: 5), KEvent(title: "Dentist", start: .now.addingTimeInterval(-86400*3), end: .now.addingTimeInterval(-86400*3+60), colorIndex: 1)] }
        let m = KMusicPlayer.shared
        if m.library.isEmpty { m.library = ["Paper Lanterns","Night Drive","Tidewater","Slow Comet","Glass Garden"].enumerated().map { KTrack(file: "x\($0.offset)", title: $0.element, artist: "Kestrel Demo", album: "Unknown Album", duration: 180 + Double($0.offset)*17, pinned: $0.offset < 2) } }
        m.current = m.library.first; m.isPlaying = true; m.progress = 0.35
        if screen == "stopwatch" { KTimers.shared.toggleStopwatch() }
        UserDefaults.standard.set(true, forKey: "x"); if screen == "timerrun" { KTimers.shared.startTimer(300) }
    }
    var body: some Scene { WindowGroup { root.environmentObject(os).preferredColorScheme(ProcessInfo.processInfo.environment["KDARK"] == nil ? .light : .dark) } }
    @ViewBuilder var root: some View {
        GeometryReader { geo in
            ZStack {
                WallpaperView(index: 6).ignoresSafeArea()
                if screen == "player" { KNowPlaying() }
                else {
                    let raw = screen == "stopwatch" || screen == "timer" || screen == "timerrun" ? "clock" : screen
                    KHost(app: AppID(rawValue: raw)!, payload: screen == "stopwatch" ? "stopwatch" : screen.hasPrefix("timer") ? "timer" : ProcessInfo.processInfo.environment["KPAYLOAD"], size: geo.size, top: geo.safeAreaInsets.top)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
enum KFileKind { static func isMovie(_ url: URL) -> Bool { false } }
struct KExitButtonSection: View { var body: some View { EmptyView() } }
@MainActor final class KControlCenterStore { static let shared = KControlCenterStore(); func reset() {} }
struct KSE: Identifiable { let id = 0; let name = "Web" }
enum KBrowserSearch { static let engines: [(name: String, url: String)] = [("Web", "")] }

@available(iOS 26.0, *) struct KHost: View {
    let app: AppID; let payload: String?; let size: CGSize; let top: Double
    @EnvironmentObject var os: OSState
    @State var window: KWindow?
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let window { KWindowView(window: window, isFront: true, slot: nil, layer: size) }
        }
        .onAppear {
            os.screenFrame = CGRect(origin: .zero, size: size); os.safeTop = top
            os.desktopFrame = CGRect(x: 10, y: 10, width: size.width - 20, height: size.height - 40)
            window = KWindow(app: app, payload: payload, frame: CGRect(x: 26, y: 26, width: size.width - 52, height: size.height - 80))
        }
    }
}
