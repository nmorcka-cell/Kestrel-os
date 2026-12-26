import SwiftUI

/// A small, moving picture of a theme: the lock screen or the Home Screen as
/// it would look, drawn with the real wallpaper, glass and icons.
@available(iOS 26.0, *)
struct KThemePreview: View {
    let theme: KTheme
    var showsLockScreen = false
    var isLive = true

    private static let apps: [AppID] = [.photos, .music, .notes, .calendar, .maps, .weather, .files, .store]
    private static let dock: [AppID] = [.browser, .settings, .camera, .library]

    var body: some View {
        GeometryReader { geo in
            let unit = min(geo.size.width, geo.size.height)
            let icon = unit * 0.15
            ZStack {
                if theme.wallpaperIndex == -1 {
                    WallpaperView(index: -1)
                } else {
                    KLiveWallpaper(wall: theme.wallpaper, speed: theme.speed, isPaused: !isLive || !theme.isAnimated)
                }
                if showsLockScreen {
                    lockScreen(unit: unit)
                } else {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(icon), spacing: unit * 0.065), count: 4), spacing: unit * 0.07) {
                            ForEach(Self.apps) { self.icon($0, size: icon) }
                        }
                        Spacer(minLength: 0)
                        HStack(spacing: unit * 0.05) {
                            ForEach(Self.dock) { self.icon($0, size: icon * 0.92) }
                        }
                        .padding(unit * 0.035)
                        .glassEffect((GlassLook(rawValue: theme.glassLook) ?? .frosted).glass, in: .rect(cornerRadius: unit * 0.08))
                        .padding(.bottom, unit * 0.05)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of \(theme.name)")
    }

    private func icon(_ app: AppID, size: Double) -> some View {
        AppIcon(app: app, size: size, styleOverride: IconStyle(rawValue: theme.iconStyle) ?? .standard,
                shapeOverride: theme.iconShape, accentOverride: theme.accent)
    }

    private func lockScreen(unit: Double) -> some View {
        VStack(spacing: 0) {
            Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(.system(size: unit * 0.05, weight: .semibold))
            LockClockText(text: "9:41", size: unit * 0.3, style: .frosted,
                          font: KLockFont(rawValue: theme.lockFont) ?? .rounded, color: KLockColor.color(theme.lockColor))
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(.top, unit * 0.16)
    }
}
