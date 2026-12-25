import SwiftUI

@available(iOS 26.0, *)
struct AppWindow: View {
    let app: AppID
    @EnvironmentObject private var os: OSState
    @State private var dragY: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            StatusBar(foreground: .primary)
            app.content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            HomeBar()
                .gesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged { value in dragY = value.translation.height }
                        .onEnded { value in
                            if value.translation.height < -60 || value.predictedEndTranslation.height < -200 {
                                os.goHome()
                            } else {
                                withAnimation(.spring()) { dragY = 0 }
                            }
                        }
                )
                .onTapGesture { os.goHome() }
        }
        .background(Color(.systemBackground).ignoresSafeArea())
        .scaleEffect(1 + min(0, dragY) / 1400)
        .offset(y: min(0, dragY) / 2)
    }
}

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
    @ViewBuilder
    var content: some View {
        switch self {
        case .calculator: CalculatorApp()
        case .notes: NotesApp()
        case .clock: ClockApp()
        case .sketch: SketchApp()
        case .snake: SnakeApp()
        case .tiles: TilesApp()
        case .weather: WeatherApp()
        case .checklist: ChecklistApp()
        case .settings: SettingsApp()
        case .about: SystemApp()
        case .apps: AppsLauncherApp()
        case .credits: CreditsApp()
        case .perch: PerchApp()
        }
    }
}
