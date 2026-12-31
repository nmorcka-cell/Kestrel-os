// Modified for Kestrel OS V2 on 2026-12-31.
import SwiftUI

@available(iOS 26.0, *)
struct HomeBar: View {
    var body: some View {
        Capsule()
            .fill(Color.primary.opacity(0.55))
            .frame(width: 140, height: 5)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .accessibilityLabel("Go home")
            .accessibilityAddTraits(.isButton)
    }
}

@available(iOS 26.0, *)
extension AppID {
    /// Each app's view, as a window shows it.
    @ViewBuilder
    var content: some View {
        switch self {
        case .apps: AppsLauncherApp()
        case .perch: PerchApp()
        case .settings: SettingsApp()
        case .credits: CreditsApp()
        case .files: KFilesApp()
        case .photos: KPhotosApp()
        case .camera: KCameraApp()
        case .music: KMusicApp()
        case .browser: KBrowserApp()
        case .notes: KNotesApp()
        case .calculator: KCalculatorApp()
        case .clock: KClockApp()
        case .weather: WeatherApp()
        case .reminders: KRemindersApp()
        case .calendar: KCalendarApp()
        case .journal: KJournalApp()
        case .memos: KMemosApp()
        case .maps: KMapsApp()
        case .translate: KTranslateApp()
        case .assistant: KAssistantApp()
        case .studio: KStudioApp()
        case .preview: KPreviewApp()
        case .toolbox: KToolboxApp()
        case .tinker: KTinkerApp()
        case .store: KStoreApp()
        case .library: EmptyView()
        case .sign: KSignApp()
        case .arcade: KArcadeApp()
        case .pixelPad: PixelPadApp()
        case .iconLab: IconLabApp()
        case .sketchPad: KSketchPadApp()
        case .focusRoom: KFocusRoom()
        case .webApps: KWebAppsView()
        }
    }
}

/// Each app sits on its own soft backdrop with its own accent, instead of
/// plain white lists. Lists and forms let it show through, and their rows
/// become cards. `KWindowView` draws the backdrop behind the title bar too.
@available(iOS 26.0, *)
struct KAppBackdrop: ViewModifier {
    static let enabledKey = "os.appBackdrops"

    let app: AppID
    @Environment(\.colorScheme) private var scheme
    @AppStorage(KAppBackdrop.enabledKey) private var enabled = true
    @AppStorage(SettingsKey.accent) private var accent = 0
    @ObservedObject private var colors = KPaletteStore.shared

    func body(content: Content) -> some View {
        if enabled {
            content
                .scrollContentBackground(.hidden)
                .background { KClearContainers() }
                .tint(app == .settings ? Theme.accent(accent) : colors.palette.tint(for: app, in: scheme))
        } else {
            content
        }
    }
}

@available(iOS 26.0, *)
extension AppID {
    /// The app's color for buttons and text: darker on light backdrops and
    /// lighter on dark ones, so it stays readable.
    func accent(in scheme: ColorScheme) -> Color {
        switch self {
        // Their own colors are close to black.
        case .clock, .calculator, .camera:
            scheme == .dark ? .orange : Color.orange.mix(with: .black, by: 0.2)
        case .notes, .photos:
            scheme == .dark ? colors[0] : colors[1].mix(with: .black, by: 0.25)
        case .tinker, .translate, .sign:
            scheme == .dark ? colors[0].mix(with: .white, by: 0.3) : colors[0]
        default:
            scheme == .dark ? colors[0] : colors[0].mix(with: .black, by: 0.2)
        }
    }
}
