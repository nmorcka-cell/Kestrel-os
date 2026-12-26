import SwiftUI

/// Kestrel OS widgets, for the Home Screen and Notification Center.
@available(iOS 26.0, *)
struct KWidgetView: View {
    let kind: String
    let wide: Bool
    let size: CGSize

    var body: some View {
        Group {
            switch kind {
            case "clock": KClockWidget(wide: wide)
            case "worldclock": KWorldClockWidget(wide: wide)
            case "calendar": KCalendarWidget(wide: wide)
            case "weather": KWeatherWidget(wide: wide)
            case "battery": KBatteryWidget(wide: wide)
            case "music": KMusicWidget(wide: wide)
            case "reminders": KRemindersWidget(wide: wide)
            case "notes": KNotesWidget(wide: wide)
            case "photos": KPhotosWidget()
            case "screentime": KScreenTimeWidget(wide: wide)
            default: KClockWidget(wide: wide)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .kestrelGlass(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
    }
}

@available(iOS 26.0, *)
private struct KWidgetHeader: View {
    let title: String
    let symbol: String
    var color: Color = .white

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.bold))
            .textCase(.uppercase)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

@available(iOS 26.0, *)
struct KClockWidget: View {
    let wide: Bool
    @AppStorage(SettingsKey.use24h) private var use24h = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 18) {
                KAnalogClock(date: context.date)
                    .frame(width: wide ? 120 : 110, height: wide ? 120 : 110)
                if wide {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(context.date, format: .dateTime.weekday(.wide))
                            .font(.caption.weight(.bold)).textCase(.uppercase).opacity(0.8)
                        Text(TimeText.time(context.date, use24h: use24h))
                            .font(.system(size: 44, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text(context.date, format: .dateTime.month(.wide).day()).font(.subheadline).opacity(0.85)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// An analog clock face, drawn in Kestrel's own style.
@available(iOS 26.0, *)
struct KAnalogClock: View {
    let date: Date
    var zone: TimeZone = .current

    var body: some View {
        var cal = Calendar.current
        cal.timeZone = zone
        let parts = cal.dateComponents([.hour, .minute, .second], from: date)
        let h = Double(parts.hour ?? 0), m = Double(parts.minute ?? 0), s = Double(parts.second ?? 0)
        return GeometryReader { geo in
            let r = min(geo.size.width, geo.size.height) / 2
            ZStack {
                Circle().fill(.white.opacity(0.12))
                ForEach(0..<12) { i in
                    Capsule()
                        .fill(.white.opacity(i % 3 == 0 ? 0.9 : 0.4))
                        .frame(width: 2, height: i % 3 == 0 ? r * 0.16 : r * 0.08)
                        .offset(y: -r * 0.82)
                        .rotationEffect(.degrees(Double(i) * 30))
                }
                hand(width: 4, length: r * 0.5, angle: (h.truncatingRemainder(dividingBy: 12) + m / 60) * 30)
                hand(width: 3, length: r * 0.72, angle: (m + s / 60) * 6)
                hand(width: 1.2, length: r * 0.8, angle: s * 6, color: .orange)
                Circle().fill(.orange).frame(width: 7, height: 7)
            }
            .frame(width: r * 2, height: r * 2)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }

    private func hand(width: CGFloat, length: CGFloat, angle: Double, color: Color = .white) -> some View {
        Capsule()
            .fill(color)
            .frame(width: width, height: length)
            .offset(y: -length / 2)
            .rotationEffect(.degrees(angle))
    }
}

@available(iOS 26.0, *)
struct KWorldClockWidget: View {
    let wide: Bool
    @AppStorage(SettingsKey.use24h) private var use24h = false
    private let zones: [(String, String)] = [("New York", "America/New_York"), ("London", "Europe/London"), ("Tokyo", "Asia/Tokyo"), ("Sydney", "Australia/Sydney")]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let shown = Array(zones.prefix(wide ? 4 : 2))
            HStack(spacing: 10) {
                ForEach(shown, id: \.1) { zone in
                    let tz = TimeZone(identifier: zone.1) ?? .current
                    VStack(spacing: 6) {
                        KAnalogClock(date: context.date, zone: tz).frame(width: 64, height: 64)
                        Text(zone.0).font(.caption.weight(.semibold)).lineLimit(1)
                        Text(TimeText.time(context.date, use24h: use24h, zone: tz)).font(.caption2).opacity(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

@available(iOS 26.0, *)
struct KCalendarWidget: View {
    let wide: Bool
    @AppStorage(SettingsKey.accent) private var accent = 0
    @ObservedObject private var events = KEventStore.shared

    var body: some View {
        let today = Date()
        let upcoming = events.upcoming(limit: wide ? 3 : 2)
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(today, format: .dateTime.weekday(.wide))
                    .font(.caption.weight(.bold)).textCase(.uppercase)
                    .foregroundStyle(Theme.accent(accent))
                Text(today, format: .dateTime.day())
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                if !wide {
                    if let first = upcoming.first {
                        Text(first.title).font(.caption.weight(.semibold)).lineLimit(1)
                        Text(first.start, format: .dateTime.hour().minute()).font(.caption2).opacity(0.75)
                    } else {
                        Text("No more events today").font(.caption).opacity(0.75)
                    }
                }
            }
            if wide {
                VStack(alignment: .leading, spacing: 8) {
                    if upcoming.isEmpty {
                        Text("No upcoming events").font(.subheadline).opacity(0.75)
                    }
                    ForEach(upcoming) { event in
                        HStack(spacing: 8) {
                            Capsule().fill(event.color).frame(width: 4, height: 30)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(event.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Text(event.start, format: .dateTime.weekday(.abbreviated).hour().minute()).font(.caption).opacity(0.75)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@available(iOS 26.0, *)
struct KWeatherWidget: View {
    let wide: Bool
    @AppStorage("app.weather.city") private var cityIndex = 0

    var body: some View {
        let city = WeatherData.cities[max(0, min(cityIndex, WeatherData.cities.count - 1))]
        let now = WeatherData.current(for: city)
        let days = WeatherData.daily(for: city).prefix(4)
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(city.name).font(.subheadline.weight(.semibold))
                Text("\(now.temp)°").font(.system(size: 44, weight: .light, design: .rounded))
                Image(systemName: now.symbol).symbolRenderingMode(.multicolor)
                Text(now.condition).font(.caption.weight(.semibold))
                Text("H:\(now.high)° L:\(now.low)°").font(.caption2).opacity(0.8)
            }
            if wide {
                Spacer()
                HStack(spacing: 14) {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, item in
                        VStack(spacing: 6) {
                            Text(item.0, format: .dateTime.weekday(.abbreviated)).font(.caption.weight(.semibold))
                            Image(systemName: item.1.symbol).symbolRenderingMode(.multicolor)
                            Text("\(item.1.high)°").font(.caption)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LinearGradient(colors: [Color(red: 0.2, green: 0.5, blue: 0.95).opacity(0.6), .clear], startPoint: .top, endPoint: .bottom))
    }
}

@available(iOS 26.0, *)
struct KBatteryWidget: View {
    let wide: Bool
    @ObservedObject private var battery = KBattery.shared
    @AppStorage(SettingsKey.deviceName) private var deviceName = "Kestrel"

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(.white.opacity(0.2), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: battery.level)
                    .stroke(battery.level < 0.2 ? Color.red : Color.green, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: battery.isCharging ? "bolt.fill" : "ipad.landscape").font(.title3)
            }
            .frame(width: 72, height: 72)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(battery.percent)%").font(.system(size: 32, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(deviceName).font(.subheadline).opacity(0.85).lineLimit(1)
                if let minutes = battery.minutesToFull {
                    Text("Full in \(minutes / 60)h \(minutes % 60)m").font(.caption).opacity(0.8)
                } else if battery.isCharging {
                    Text("Charging").font(.caption).opacity(0.8)
                }
            }
            if wide { Spacer() }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

@available(iOS 26.0, *)
struct KMusicWidget: View {
    let wide: Bool
    @ObservedObject private var music = KMusicPlayer.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                KArtwork(track: music.current, size: wide ? 70 : 56)
                if wide {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(music.current?.title ?? "Not Playing").font(.headline).lineLimit(1)
                        Text(music.current?.artist ?? "Add songs in Music").font(.subheadline).opacity(0.75).lineLimit(1)
                    }
                }
            }
            if !wide {
                Text(music.current?.title ?? "Not Playing").font(.subheadline.weight(.semibold)).lineLimit(1)
            }
            Spacer(minLength: 0)
            HStack(spacing: 22) {
                Button { music.previous() } label: { Image(systemName: "backward.fill") }
                Button { music.toggle() } label: {
                    Image(systemName: music.isPlaying ? "pause.fill" : "play.fill").font(.title2)
                        .contentTransition(.symbolEffect(.replace))
                }
                Button { music.next() } label: { Image(systemName: "forward.fill") }
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LinearGradient(colors: [Color(red: 0.95, green: 0.3, blue: 0.45).opacity(0.45), .clear], startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}

/// Reminders you can tick off right on the widget.
@available(iOS 26.0, *)
struct KRemindersWidget: View {
    let wide: Bool
    @ObservedObject private var store = KReminderStore.shared

    var body: some View {
        let open = store.items.filter { !$0.done }
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                KWidgetHeader(title: "Reminders", symbol: "checklist", color: .blue)
                Spacer()
                Text("\(open.count)").font(.title3.bold())
            }
            if open.isEmpty {
                Text("All done").font(.subheadline).opacity(0.75)
            }
            ForEach(open.prefix(wide ? 4 : 3)) { item in
                Button {
                    withAnimation { store.toggle(item) }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "circle").foregroundStyle(.blue)
                        Text(item.title).font(.subheadline).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@available(iOS 26.0, *)
struct KNotesWidget: View {
    let wide: Bool
    @ObservedObject private var store = KNotesStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            KWidgetHeader(title: "Notes", symbol: "note.text", color: .yellow)
            if let note = store.notes.first {
                Text(note.title).font(.headline).lineLimit(1)
                Text(note.preview).font(.subheadline).opacity(0.8).lineLimit(wide ? 3 : 4)
            } else {
                Text("No notes yet").font(.subheadline).opacity(0.75)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// A photo from Kestrel Photos that changes every hour.
@available(iOS 26.0, *)
struct KPhotosWidget: View {
    var body: some View {
        let photos = KPhotoLibrary.shared.items
        let hour = Int(Date().timeIntervalSince1970 / 3600)
        ZStack(alignment: .bottomLeading) {
            if !photos.isEmpty, let image = KPhotoLibrary.shared.thumbnail(for: photos[hour % photos.count], size: 600) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                LinearGradient(colors: AppID.photos.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(alignment: .leading) {
                    Image(systemName: "photo.on.rectangle").font(.title)
                    Text("Your photos show here").font(.caption.weight(.semibold))
                }
                .padding(16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

@available(iOS 26.0, *)
struct KScreenTimeWidget: View {
    let wide: Bool

    var body: some View {
        let usage = KScreenTime.usage(on: Date()).sorted { $0.value > $1.value }
        let total = max(1, usage.reduce(0) { $0 + $1.value })
        VStack(alignment: .leading, spacing: 8) {
            KWidgetHeader(title: "Screen Time", symbol: "hourglass", color: .purple)
            Text(KScreenTime.format(KScreenTime.total(on: Date()))).font(.system(size: 30, weight: .semibold, design: .rounded))
            ForEach(usage.prefix(wide ? 3 : 2), id: \.key) { item in
                HStack(spacing: 6) {
                    Text(KScreenTime.displayName(item.key)).font(.caption).lineLimit(1)
                    Spacer()
                    Capsule().fill(.purple).frame(width: max(4, 70 * CGFloat(item.value) / CGFloat(total)), height: 6)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
