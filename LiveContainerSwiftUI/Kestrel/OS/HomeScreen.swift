import SwiftUI

@available(iOS 26.0, *)
struct HomeScreen: View {
    @EnvironmentObject private var os: OSState
    @AppStorage(SettingsKey.showLabels) private var showLabels = true
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Namespace private var glassSpace

    static let dockApps: [AppID] = [.apps, .notes, .calculator, .settings]

    private var gridApps: [AppID] {
        AppID.allCases.filter { !HomeScreen.dockApps.contains($0) }
    }

    private var iconSize: CGFloat { sizeClass == .regular ? 78 : 62 }

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
                        ClockWidget()
                        WeatherWidget()
                        CalendarWidget()
                        BatteryWidget()
                        ChecklistWidget()
                    }
                    .frame(maxWidth: 760)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: iconSize + 18), spacing: 18)], spacing: 24) {
                        ForEach(gridApps) { app in
                            AppIconButton(app: app, size: iconSize, showLabel: showLabels)
                        }
                    }
                    .frame(maxWidth: 760)
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity)
            }

            GlassEffectContainer(spacing: 24) {
                VStack(spacing: 12) {
                    if os.showSearch {
                        SearchPanel()
                            .kestrelGlass(RoundedRectangle(cornerRadius: 30, style: .continuous))
                            .glassEffectID("search", in: glassSpace)
                    } else {
                        Button {
                            os.toggleSearch(true)
                        } label: {
                            Label("Search", systemImage: "magnifyingglass")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 9)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .kestrelGlass(Capsule(), interactive: true)
                        .glassEffectID("search", in: glassSpace)
                    }

                    Dock(apps: HomeScreen.dockApps, iconSize: iconSize)
                        .glassEffectID("dock", in: glassSpace)
                }
            }
            .environment(\.colorScheme, .dark)
            .frame(maxWidth: 640)
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .scaleEffect(os.openApp == nil ? 1 : 0.92)
        .blur(radius: os.openApp == nil ? 0 : 8)
    }
}

/// Search across the apps, opened from the glass pill above the dock.
@available(iOS 26.0, *)
struct SearchPanel: View {
    @EnvironmentObject private var os: OSState
    @State private var query = ""
    @FocusState private var focused: Bool

    private var results: [AppID] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        if q.isEmpty { return Array(AppID.allCases.prefix(6)) }
        return AppID.allCases.filter { $0.name.lowercased().contains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                TextField("Search Kestrel OS", text: $query)
                    .focused($focused)
                    .submitLabel(.go)
                    .onSubmit {
                        if let first = results.first { os.open(first) }
                    }
                Button {
                    os.toggleSearch(false)
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 30, height: 30)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .kestrelGlass(Circle(), interactive: true)
                .accessibilityLabel("Close search")
            }
            .font(.title3)

            Text(query.isEmpty ? "SUGGESTED" : "APPS")
                .font(.caption.weight(.bold))
                .opacity(0.7)

            if results.isEmpty {
                Text("No apps match \u{201C}\(query)\u{201D}")
                    .font(.subheadline)
                    .opacity(0.8)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 12)], spacing: 14) {
                    ForEach(results) { app in
                        AppIconButton(app: app, size: 48, showLabel: true)
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(18)
        .onAppear { focused = true }
    }
}

@available(iOS 26.0, *)
struct AppIcon: View {
    let app: AppID
    let size: CGFloat
    /// Lets Settings preview a style before it is picked.
    var styleOverride: IconStyle? = nil
    @AppStorage(SettingsKey.iconStyle) var iconStyle = 0
    @AppStorage(SettingsKey.accent) var accent = 0

    private var style: IconStyle { styleOverride ?? IconStyle(rawValue: iconStyle) ?? .standard }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: size * 0.26, style: .continuous) }

    var body: some View {
        Group {
            switch style {
            case .standard:
                shape
                    .fill(LinearGradient(colors: app.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(shape.stroke(.white.opacity(0.18), lineWidth: 1))
                    .overlay(glyph.foregroundStyle(.white))
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
            case .dark:
                shape
                    .fill(LinearGradient(colors: [Color(white: 0.17), Color(white: 0.05)], startPoint: .top, endPoint: .bottom))
                    .overlay(shape.stroke(.white.opacity(0.12), lineWidth: 1))
                    .overlay(glyph.foregroundStyle(LinearGradient(colors: app.colors, startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
            case .clear:
                glyph
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .kestrelGlass(shape)
            case .tinted:
                glyph
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .kestrelGlass(shape, tint: Theme.accent(accent).opacity(0.75))
            }
        }
        .frame(width: size, height: size)
    }

    private var glyph: some View {
        Image(systemName: app.symbol)
            .font(.system(size: size * 0.44, weight: .semibold))
    }
}

@available(iOS 26.0, *)
struct AppIconButton: View {
    @EnvironmentObject private var os: OSState
    let app: AppID
    let size: CGFloat
    var showLabel: Bool = true
    @State var iconFrame: CGRect = .zero

    var body: some View {
        Button {
            os.open(app, from: iconFrame)
        } label: {
            VStack(spacing: 6) {
                AppIcon(app: app, size: size)
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .global)
                    } action: { newFrame in
                        iconFrame = newFrame
                    }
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

@available(iOS 26.0, *)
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
        .kestrelGlass(RoundedRectangle(cornerRadius: 38, style: .continuous))
    }
}

@available(iOS 26.0, *)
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
                    .contentTransition(.numericText())
                Text(context.date, format: .dateTime.month(.wide).day())
                    .font(.subheadline)
                    .opacity(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        }
        .widgetCard()
    }
}

@available(iOS 26.0, *)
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
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .widgetCard(interactive: true)
    }
}

/// A month view, with today picked out in the accent colour.
@available(iOS 26.0, *)
struct CalendarWidget: View {
    @AppStorage(SettingsKey.accent) private var accent = 0

    var body: some View {
        let cal = Calendar.current
        let today = Date()
        let day = cal.component(.day, from: today)
        let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: today)) ?? today
        let leading = (cal.component(.weekday, from: monthStart) - cal.firstWeekday + 7) % 7
        let daysInMonth = cal.range(of: .day, in: .month, for: today)?.count ?? 30
        let cells: [Int] = Array(repeating: 0, count: leading) + Array(1...daysInMonth)
        let accentColor = Theme.accent(accent)

        VStack(alignment: .leading, spacing: 6) {
            Text(today, format: .dateTime.month(.wide))
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(accentColor)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 3) {
                ForEach(Array(cells.enumerated()), id: \.offset) { item in
                    CalendarDayCell(number: item.element, isToday: item.element == day, accent: accentColor)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
        .widgetCard()
    }
}

@available(iOS 26.0, *)
struct CalendarDayCell: View {
    let number: Int
    let isToday: Bool
    let accent: Color

    var body: some View {
        Text(number == 0 ? "" : "\(number)")
            .font(.system(size: 10, weight: isToday ? .bold : .medium, design: .rounded))
            .frame(width: 16, height: 14)
            .background {
                if isToday {
                    Circle().fill(accent).frame(width: 17, height: 17)
                }
            }
    }
}

/// The pretend battery as a ring.
@available(iOS 26.0, *)
struct BatteryWidget: View {
    @AppStorage(SettingsKey.deviceName) private var deviceName = "Kestrel"

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let level = FakeBattery.level(at: context.date)
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(.white.opacity(0.2), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: level)
                        .stroke(level < 0.2 ? Color.red : Color.green, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "bolt.fill").font(.callout)
                }
                .frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Int(level * 100))%")
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text(deviceName)
                        .font(.subheadline)
                        .opacity(0.85)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        }
        .widgetCard()
    }
}

/// The next few things on the Checklist.
@available(iOS 26.0, *)
struct ChecklistWidget: View {
    @EnvironmentObject private var os: OSState
    @AppStorage("app.checklist") private var stored = Data()

    var body: some View {
        let items = (try? JSONDecoder().decode([ChecklistItem].self, from: stored)) ?? []
        let open = Array(items.filter { !$0.done }.prefix(3))
        let remaining = items.filter { !$0.done }.count
        Button {
            os.open(.checklist)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(items.isEmpty ? "CHECKLIST" : "\(remaining) LEFT")
                    .font(.caption.weight(.bold))
                    .opacity(0.8)
                if items.isEmpty {
                    Text("Open Checklist to start a list.")
                        .font(.subheadline)
                } else if open.isEmpty {
                    Label("All done!", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                } else {
                    ForEach(open) { item in
                        HStack(spacing: 6) {
                            Image(systemName: "circle").font(.caption)
                            Text(item.text).font(.subheadline).lineLimit(1)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .widgetCard(interactive: true)
    }
}

@available(iOS 26.0, *)
extension View {
    func widgetCard(interactive: Bool = false) -> some View {
        self
            .foregroundStyle(.white)
            .padding(16)
            .kestrelGlass(RoundedRectangle(cornerRadius: 28, style: .continuous), interactive: interactive)
            .environment(\.colorScheme, .dark)
    }
}
