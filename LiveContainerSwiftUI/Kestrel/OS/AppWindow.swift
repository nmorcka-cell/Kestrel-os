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
        }
    }
}
