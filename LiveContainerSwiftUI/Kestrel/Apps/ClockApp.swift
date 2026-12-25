import SwiftUI

@available(iOS 26.0, *)
struct ClockApp: View {
    enum Tab: String, CaseIterable, Identifiable {
        case world = "World"
        case stopwatch = "Stopwatch"
        case timer = "Timer"
        var id: String { rawValue }
    }

    @State private var tab: Tab = .world

    var body: some View {
        VStack(spacing: 0) {
            Picker("Mode", selection: $tab) {
                ForEach(Tab.allCases) { t in
                    Text(t.rawValue).tag(t)
                }
            }
            .pickerStyle(.segmented)
            .padding()
            .frame(maxWidth: 520)

            switch tab {
            case .world: WorldClockView()
            case .stopwatch: StopwatchView()
            case .timer: CountdownView()
            }
        }
    }
}

@available(iOS 26.0, *)
struct WorldClockView: View {
    @AppStorage(SettingsKey.use24h) private var use24h = false

    private struct City: Identifiable {
        let name: String
        let zoneID: String
        var id: String { name }
    }

    private let cities: [City] = [
        City(name: "Local", zoneID: TimeZone.current.identifier),
        City(name: "New York", zoneID: "America/New_York"),
        City(name: "Los Angeles", zoneID: "America/Los_Angeles"),
        City(name: "London", zoneID: "Europe/London"),
        City(name: "Paris", zoneID: "Europe/Paris"),
        City(name: "Dubai", zoneID: "Asia/Dubai"),
        City(name: "Tokyo", zoneID: "Asia/Tokyo"),
        City(name: "Sydney", zoneID: "Australia/Sydney")
    ]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            List(cities) { city in
                let zone = TimeZone(identifier: city.zoneID) ?? .current
                HStack {
                    VStack(alignment: .leading) {
                        Text(offsetText(zone, at: context.date))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(city.name).font(.title3)
                    }
                    Spacer()
                    Text(TimeText.time(context.date, use24h: use24h, zone: zone))
                        .font(.system(size: 40, weight: .light, design: .rounded))
                        .monospacedDigit()
                    if !use24h {
                        Text(TimeText.ampm(context.date, zone: zone))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.plain)
        }
    }

    private func offsetText(_ zone: TimeZone, at date: Date) -> String {
        let diff = zone.secondsFromGMT(for: date) - TimeZone.current.secondsFromGMT(for: date)
        if diff == 0 { return "Today, same time" }
        let hours = Double(diff) / 3600
        let text = hours == hours.rounded() ? String(Int(hours)) : String(format: "%.1f", hours)
        return diff > 0 ? "+\(text) hrs" : "\(text) hrs"
    }
}

@available(iOS 26.0, *)
struct StopwatchView: View {
    @State private var startDate: Date? = nil
    @State private var accumulated: TimeInterval = 0
    @State private var laps: [TimeInterval] = []

    private func elapsed(at date: Date) -> TimeInterval {
        accumulated + (startDate.map { date.timeIntervalSince($0) } ?? 0)
    }

    var body: some View {
        VStack(spacing: 24) {
            TimelineView(.animation(minimumInterval: 0.03, paused: startDate == nil)) { context in
                Text(TimeText.duration(elapsed(at: context.date), hundredths: true))
                    .font(.system(size: 72, weight: .thin, design: .rounded))
                    .monospacedDigit()
                    .padding(.top, 30)
            }

            HStack(spacing: 60) {
                CircleButton(title: startDate == nil ? "Reset" : "Lap", color: Color(.systemGray4)) {
                    if startDate == nil {
                        accumulated = 0
                        laps = []
                    } else {
                        laps.insert(elapsed(at: Date()), at: 0)
                    }
                }
                CircleButton(title: startDate == nil ? "Start" : "Stop",
                             color: startDate == nil ? .green : .red) {
                    if let start = startDate {
                        accumulated += Date().timeIntervalSince(start)
                        startDate = nil
                    } else {
                        startDate = Date()
                    }
                }
            }

            List {
                ForEach(Array(laps.enumerated()), id: \.offset) { index, lap in
                    HStack {
                        Text("Lap \(laps.count - index)")
                        Spacer()
                        Text(TimeText.duration(lap, hundredths: true)).monospacedDigit()
                    }
                }
            }
            .listStyle(.plain)
        }
    }
}

@available(iOS 26.0, *)
struct CountdownView: View {
    @State private var minutes = 5
    @State private var seconds = 0
    @State private var endDate: Date? = nil
    @State private var pausedRemaining: TimeInterval? = nil
    @State private var finished = false
    @State private var now = Date()

    private let ticker = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    private var remaining: TimeInterval {
        if let end = endDate { return max(0, end.timeIntervalSince(now)) }
        if let paused = pausedRemaining { return paused }
        return TimeInterval(minutes * 60 + seconds)
    }

    private var isActive: Bool { endDate != nil || pausedRemaining != nil }

    var body: some View {
        VStack(spacing: 28) {
            if isActive {
                Text(TimeText.duration(remaining, hundredths: false))
                    .font(.system(size: 80, weight: .thin, design: .rounded))
                    .monospacedDigit()
                    .padding(.top, 40)
            } else {
                HStack(spacing: 0) {
                    Picker("Minutes", selection: $minutes) {
                        ForEach(0..<60, id: \.self) { Text("\($0) min").tag($0) }
                    }
                    .pickerStyle(.wheel)
                    Picker("Seconds", selection: $seconds) {
                        ForEach(0..<60, id: \.self) { Text("\($0) sec").tag($0) }
                    }
                    .pickerStyle(.wheel)
                }
                .frame(maxWidth: 400, maxHeight: 200)
            }

            if finished {
                Label("Time's up!", systemImage: "bell.fill")
                    .font(.title2.bold())
                    .foregroundStyle(.orange)
                    .transition(.scale)
            }

            HStack(spacing: 60) {
                CircleButton(title: "Cancel", color: Color(.systemGray4)) {
                    endDate = nil
                    pausedRemaining = nil
                    finished = false
                }
                .disabled(!isActive)
                .opacity(isActive ? 1 : 0.5)

                if endDate != nil {
                    CircleButton(title: "Pause", color: .orange) {
                        pausedRemaining = remaining
                        endDate = nil
                    }
                } else {
                    CircleButton(title: pausedRemaining == nil ? "Start" : "Resume", color: .green) {
                        let total = remaining
                        guard total > 0 else { return }
                        finished = false
                        now = Date()
                        endDate = Date().addingTimeInterval(total)
                        pausedRemaining = nil
                    }
                }
            }
            Spacer()
        }
        .onReceive(ticker) { date in
            now = date
            if let end = endDate, date >= end {
                endDate = nil
                pausedRemaining = nil
                withAnimation(.spring()) { finished = true }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
    }
}

@available(iOS 26.0, *)
struct CircleButton: View {
    let title: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .kestrelGlass(Circle(), tint: color, interactive: true)
    }
}
