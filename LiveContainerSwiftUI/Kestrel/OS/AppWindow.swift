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
        }
    }
}

/// Kestrel OS 4.5: each app sits on its own tinted, glassy backdrop with its
/// own accent, instead of plain white lists. Lists and forms let it show
/// through, and their rows become frosted cards.
@available(iOS 26.0, *)
struct KAppBackdrop: ViewModifier {
    let app: AppID
    @Environment(\.colorScheme) private var scheme
    @AppStorage("os.appBackdrops") private var enabled = true

    func body(content: Content) -> some View {
        if enabled {
            content
                .scrollContentBackground(.hidden)
                .tint(app.colors[0])
                .background {
                    ZStack {
                        (scheme == .dark ? Color(white: 0.06) : Color(white: 0.95))
                        LinearGradient(colors: [app.colors[0].opacity(scheme == .dark ? 0.35 : 0.22),
                                                (app.colors.count > 1 ? app.colors[1] : app.colors[0]).opacity(scheme == .dark ? 0.18 : 0.10),
                                                .clear],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                        GeometryReader { geo in
                            Circle()
                                .fill(app.colors[0].opacity(scheme == .dark ? 0.28 : 0.18))
                                .frame(width: geo.size.width * 0.7)
                                .blur(radius: 80)
                                .offset(x: geo.size.width * 0.45, y: -geo.size.height * 0.15)
                        }
                    }
                    .ignoresSafeArea()
                }
        } else {
            content
        }
    }
}
