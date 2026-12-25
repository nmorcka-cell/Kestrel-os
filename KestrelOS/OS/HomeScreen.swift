import SwiftUI

struct HomeScreen: View {
    @EnvironmentObject private var os: OSState
    @AppStorage(SettingsKey.showLabels) private var showLabels = true
    @Environment(\.horizontalSizeClass) private var sizeClass

    static let dockApps: [AppID] = [.notes, .calculator, .sketch, .settings]

    private var gridApps: [AppID] {
        AppID.allCases.filter { !HomeScreen.dockApps.contains($0) }
    }

    private var iconSize: CGFloat { sizeClass == .regular ? 78 : 62 }

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {
                    HStack(spacing: 16) {
                        ClockWidget()
                        WeatherWidget()
                    }
                    .frame(maxWidth: 640)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: iconSize + 18), spacing: 18)], spacing: 24) {
                        ForEach(gridApps) { app in
                            AppIconButton(app: app, size: iconSize, showLabel: showLabels)
                        }
                    }
                    .frame(maxWidth: 760)
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .frame(maxWidth: .infinity)
            }
            Dock(apps: HomeScreen.dockApps, iconSize: iconSize)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
        }
    }
}

struct AppIcon: View {
    let app: AppID
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(LinearGradient(colors: app.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            )
            .overlay(
                Image(systemName: app.symbol)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(.white)
            )
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
    }
}

struct AppIconButton: View {
    @EnvironmentObject private var os: OSState
    let app: AppID
    let size: CGFloat
    var showLabel: Bool = true

    var body: some View {
        Button {
            os.open(app)
        } label: {
            VStack(spacing: 6) {
                AppIcon(app: app, size: size)
                if showLabel {
                    Text(app.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .shadow(color: .black.opacity(0.4), radius: 2)
                }
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(app.name)
    }
}

struct Dock: View {
    let apps: [AppID]
    let iconSize: CGFloat

    var body: some View {
        HStack(spacing: iconSize * 0.35) {
            ForEach(apps) { app in
                AppIconButton(app: app, size: iconSize, showLabel: false)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 34, style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}

struct ClockWidget: View {
    @AppStorage(SettingsKey.use24h) private var use24h = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(alignment: .leading, spacing: 4) {
                Text(context.date, format: .dateTime.weekday(.wide))
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .opacity(0.8)
                Text(TimeText.time(context.date, use24h: use24h))
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(context.date, format: .dateTime.month(.wide).day())
                    .font(.subheadline)
                    .opacity(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        }
        .widgetCard()
    }
}

struct WeatherWidget: View {
    @EnvironmentObject private var os: OSState
    @AppStorage("app.weather.city") private var cityIndex = 0

    var body: some View {
        let city = WeatherData.cities[max(0, min(cityIndex, WeatherData.cities.count - 1))]
        let now = WeatherData.current(for: city)
        Button {
            os.open(.weather)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(city.name)
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .opacity(0.8)
                HStack(alignment: .firstTextBaseline) {
                    Text("\(now.temp)°")
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                    Image(systemName: now.symbol)
                        .symbolRenderingMode(.multicolor)
                        .font(.title2)
                }
                Text(now.condition)
                    .font(.subheadline)
                    .opacity(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        }
        .buttonStyle(.plain)
        .widgetCard()
    }
}

extension View {
    func widgetCard() -> some View {
        self
            .foregroundStyle(.white)
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .environment(\.colorScheme, .dark)
    }
}
