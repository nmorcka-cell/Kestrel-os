import SwiftUI

@available(iOS 26.0, *)
struct KAlarm: Identifiable, Codable, Equatable {
    var id = UUID()
    var hour: Int
    var minute: Int
    var label = "Alarm"
    var on = true
    /// Snooze length in minutes, 1 to 15, as iOS 26 lets you choose.
    var snooze = 9

    var date: Date {
        let cal = Calendar.current
        var next = cal.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
        if next <= Date() { next = cal.date(byAdding: .day, value: 1, to: next) ?? next }
        return next
    }
}

@available(iOS 26.0, *)
@MainActor
final class KAlarmStore: ObservableObject {
    static let shared = KAlarmStore()
    @Published var alarms: [KAlarm] = []
    @Published var cities: [String] = ["America/New_York", "Europe/London", "Asia/Tokyo"]

    private init() {
        alarms = KStore.load([KAlarm].self, from: "alarms.json") ?? []
        cities = KStore.load([String].self, from: "world-clock.json") ?? cities
    }

    func save() {
        alarms.sort { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
        KStore.save(alarms, to: "alarms.json")
        KStore.save(cities, to: "world-clock.json")
        for alarm in alarms {
            KLocalAlerts.cancel(id: "alarm." + alarm.id.uuidString)
            if alarm.on {
                KLocalAlerts.schedule(id: "alarm." + alarm.id.uuidString, title: alarm.label,
                                      body: "Alarm", at: alarm.date, repeatsDaily: true)
            }
        }
    }

    var nextAlarmText: String? {
        guard let next = alarms.filter({ $0.on }).min(by: { $0.date < $1.date }) else { return nil }
        return next.date.formatted(date: .omitted, time: .shortened)
    }

    func snooze(_ alarm: KAlarm) {
        KLocalAlerts.schedule(id: "snooze." + alarm.id.uuidString, title: alarm.label, body: "Snoozed alarm",
                              at: Date().addingTimeInterval(Double(alarm.snooze) * 60))
    }
}

@available(iOS 26.0, *)
struct KClockApp: View {
    @Environment(\.kPayload) private var payload
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            Tab("World Clock", systemImage: "globe", value: 0) { KWorldClockTab() }
            Tab("Alarms", systemImage: "alarm.fill", value: 1) { KAlarmsTab() }
            Tab("Stopwatch", systemImage: "stopwatch.fill", value: 2) { KStopwatchTab() }
            Tab("Timers", systemImage: "timer", value: 3) { KTimerTab() }
        }
        .onAppear {
            switch payload {
            case "alarm": tab = 1
            case "stopwatch": tab = 2
            case "timer": tab = 3
            default: break
            }
        }
    }
}

@available(iOS 26.0, *)
private struct KWorldClockTab: View {
    @ObservedObject private var store = KAlarmStore.shared
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @State private var adding = false

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                List {
                    ForEach(store.cities, id: \.self) { id in
                        let zone = TimeZone(identifier: id) ?? .current
                        HStack(spacing: 16) {
                            KAnalogClock(date: context.date, zone: zone)
                                .frame(width: 60, height: 60)
                                .environment(\.colorScheme, .dark)
                                .background(Circle().fill(.black))
                            VStack(alignment: .leading) {
                                Text(Self.cityName(id)).font(.title3)
                                HStack(spacing: 5) {
                                    Image(systemName: Self.isDay(context.date, zone) ? "sun.max.fill" : "moon.fill")
                                        .foregroundStyle(Self.isDay(context.date, zone) ? .orange : .indigo)
                                    Text(Self.offset(zone)).foregroundStyle(.secondary)
                                }
                                .font(.subheadline)
                            }
                            Spacer()
                            Text(TimeText.time(context.date, use24h: use24h, zone: zone))
                                .font(.system(.largeTitle, design: .rounded, weight: .light))
                                .monospacedDigit()
                        }
                    }
                    .onDelete { store.cities.remove(atOffsets: $0); store.save() }
                }
            }
            .navigationTitle("World Clock")
            .kPage()
            .toolbar { Button("Add City", systemImage: "plus") { adding = true } }
            .sheet(isPresented: $adding) {
                KCityPicker { id in
                    if !store.cities.contains(id) { store.cities.append(id); store.save() }
                }
            }
        }
    }

    static func cityName(_ id: String) -> String {
        id.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? id
    }

    static func isDay(_ date: Date, _ zone: TimeZone) -> Bool {
        (6..<20).contains(Calendar.current.dateComponents(in: zone, from: date).hour ?? 12)
    }

    static func offset(_ zone: TimeZone) -> String {
        let seconds = zone.secondsFromGMT() - TimeZone.current.secondsFromGMT()
        if seconds == 0 { return "Same time" }
        let hours = (Double(abs(seconds)) / 3600).formatted(.number.precision(.fractionLength(0...2)))
        return "\(hours) \(hours == "1" ? "hour" : "hours") \(seconds > 0 ? "ahead" : "behind")"
    }
}

@available(iOS 26.0, *)
private struct KCityPicker: View {
    let pick: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List(TimeZone.knownTimeZoneIdentifiers.filter { search.isEmpty || $0.localizedCaseInsensitiveContains(search) }, id: \.self) { id in
                Button(id.replacingOccurrences(of: "_", with: " ")) {
                    pick(id)
                    dismiss()
                }
            }
            .searchable(text: $search)
            .navigationTitle("Choose a City")
            .scrollContentBackground(.visible)
        }
    }
}

@available(iOS 26.0, *)
private struct KAlarmsTab: View {
    @ObservedObject private var store = KAlarmStore.shared
    @State private var editing: KAlarm?
    @State private var time = Date()

    var body: some View {
        NavigationStack {
            List {
                ForEach($store.alarms) { $alarm in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(alarm.date, format: .dateTime.hour().minute())
                                .font(.system(size: 46, weight: .light, design: .rounded))
                            Text("\(alarm.label) · snooze \(alarm.snooze) min").font(.subheadline).foregroundStyle(.secondary)
                        }
                        .opacity(alarm.on ? 1 : 0.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture { editing = alarm }
                        .accessibilityAddTraits(.isButton)
                        Toggle(alarm.label, isOn: $alarm.on).labelsHidden().tint(.green)
                            .onChange(of: alarm.on) { _, _ in store.save() }
                    }
                }
                .onDelete { store.alarms.remove(atOffsets: $0); store.save() }
            }
            .overlay {
                if store.alarms.isEmpty {
                    ContentUnavailableView("No Alarms", systemImage: "alarm", description: Text("Tap + to add one. Alarms ring as notifications, even when Kestrel OS is closed."))
                }
            }
            .navigationTitle("Alarms")
            .kPage()
            .toolbar {
                Button("Add Alarm", systemImage: "plus") {
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: Date().addingTimeInterval(3600))
                    editing = KAlarm(hour: parts.hour ?? 7, minute: parts.minute ?? 0)
                }
            }
            .sheet(item: $editing) { alarm in
                KAlarmEditor(alarm: alarm)
            }
        }
    }
}

@available(iOS 26.0, *)
private struct KAlarmEditor: View {
    @State var alarm: KAlarm
    @State private var time = Date()
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = KAlarmStore.shared

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                TextField("Label", text: $alarm.label)
                Stepper("Snooze for \(alarm.snooze) min", value: $alarm.snooze, in: 1...15)
            }
            .navigationTitle("Alarm")
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                time = Calendar.current.date(bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: Date()) ?? Date()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
                        alarm.hour = parts.hour ?? 7
                        alarm.minute = parts.minute ?? 0
                        if let i = store.alarms.firstIndex(where: { $0.id == alarm.id }) {
                            store.alarms[i] = alarm
                        } else {
                            store.alarms.append(alarm)
                        }
                        store.save()
                        dismiss()
                    }
                }
            }
        }
    }
}

@available(iOS 26.0, *)
private struct KStopwatchTab: View {
    @ObservedObject private var timers = KTimers.shared

    /// How long each lap took, newest first. The store keeps running totals.
    private var splits: [TimeInterval] {
        timers.laps.enumerated().map { index, total in
            total - (index + 1 < timers.laps.count ? timers.laps[index + 1] : 0)
        }
    }

    var body: some View {
        let splits = splits
        let isRunning = timers.stopwatchStart != nil
        ScrollView {
            VStack(spacing: 28) {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !isRunning)) { context in
                    let time = timers.stopwatchTime(at: context.date)
                    ZStack {
                        KDial(fraction: time.truncatingRemainder(dividingBy: 60) / 60)
                        Text(TimeText.duration(time, hundredths: true))
                            .font(.system(size: 52, weight: .light, design: .rounded))
                            .monospacedDigit()
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                            .padding(.horizontal, 34)
                    }
                    .frame(width: 300, height: 300)
                }
                HStack {
                    KRoundTextButton(title: isRunning ? "Lap" : "Reset", color: .primary) { withAnimation(.snappy) { timers.lapOrReset() } }
                        .disabled(!isRunning && timers.stopwatchStored == 0)
                    Spacer()
                    KRoundTextButton(title: isRunning ? "Stop" : "Start", color: isRunning ? .red : .green) { timers.toggleStopwatch() }
                }
                .frame(maxWidth: 360)
                if !splits.isEmpty {
                    let best = splits.min(), worst = splits.max()
                    VStack(spacing: 0) {
                        ForEach(Array(splits.enumerated()), id: \.offset) { index, split in
                            if index > 0 { Divider() }
                            HStack {
                                Text("Lap \(splits.count - index)")
                                Spacer()
                                if splits.count > 2 && split == best { Text("Fastest").font(.caption.weight(.semibold)) }
                                if splits.count > 2 && split == worst { Text("Slowest").font(.caption.weight(.semibold)) }
                                Text(TimeText.duration(split, hundredths: true)).monospacedDigit()
                            }
                            .foregroundStyle(splits.count > 2 && split == best ? .green : splits.count > 2 && split == worst ? .red : .primary)
                            .frame(minHeight: 44)
                        }
                    }
                    .padding(.horizontal, 18)
                    .kCard(padding: nil)
                    .frame(maxWidth: 460)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }
}

/// Sixty small marks around a circle, lit up to a point.
@available(iOS 26.0, *)
private struct KDial: View {
    let fraction: Double

    var body: some View {
        Canvas { drawing, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 4
            for i in 0..<60 {
                let angle = Double(i) / 60 * 2 * .pi - .pi / 2
                let length = i % 5 == 0 ? 16.0 : 10.0
                var mark = Path()
                mark.move(to: CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius))
                mark.addLine(to: CGPoint(x: center.x + cos(angle) * (radius - length), y: center.y + sin(angle) * (radius - length)))
                let isLit = fraction > 0 && Double(i) / 60 <= fraction
                drawing.stroke(mark, with: isLit ? .color(.orange) : .color(.primary.opacity(0.2)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

@available(iOS 26.0, *)
private struct KTimerTab: View {
    @State private var minutes = 5
    @State private var seconds = 0
    @ObservedObject private var timers = KTimers.shared

    private static let presets = [1, 3, 5, 10, 15, 30, 45, 60]

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                if timers.hasTimer { ring } else { pickers }
                HStack {
                    KRoundTextButton(title: "Cancel", color: .primary) { withAnimation(.smooth) { timers.cancelTimer() } }
                        .disabled(!timers.hasTimer)
                    Spacer()
                    let isRunning = timers.timerEnds != nil
                    KRoundTextButton(title: isRunning ? "Pause" : timers.hasTimer ? "Resume" : "Start", color: isRunning ? .orange : .green) {
                        withAnimation(.smooth) {
                            if timers.hasTimer { timers.toggleTimer() } else { timers.startTimer(Double(minutes * 60 + seconds)) }
                        }
                    }
                    .disabled(!timers.hasTimer && minutes == 0 && seconds == 0)
                }
                .frame(maxWidth: 360)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }

    private var ring: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let left = timers.timerLeft(at: context.date) ?? 0
            let fraction = timers.timerLength > 0 ? left / timers.timerLength : 0
            ZStack {
                Circle().stroke(.primary.opacity(0.1), lineWidth: 14)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Color.orange.gradient, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.25), value: fraction)
                VStack(spacing: 6) {
                    Text(TimeText.duration(left.rounded(.up), hundredths: false))
                        .font(.system(size: 62, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                    if let ends = timers.timerEnds {
                        Label(ends.formatted(date: .omitted, time: .shortened), systemImage: "bell.fill").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        Text("Paused").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 290, height: 290)
            .padding(7)
        }
        .transition(.blurReplace)
    }

    private var pickers: some View {
        VStack(spacing: 20) {
            HStack {
                Picker("Minutes", selection: $minutes) {
                    ForEach(0..<180) { Text("\($0) min").tag($0) }
                }
                Picker("Seconds", selection: $seconds) {
                    ForEach(0..<60) { Text("\($0) sec").tag($0) }
                }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: 420, maxHeight: 200)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                ForEach(Self.presets, id: \.self) { preset in
                    Button {
                        withAnimation(.smooth) { timers.startTimer(Double(preset * 60)) }
                    } label: {
                        VStack(spacing: 0) {
                            Text("\(preset)").font(.system(.title2, design: .rounded, weight: .semibold))
                            Text("min").font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 62)
                        .kCard(radius: 20, padding: nil)
                    }
                    .buttonStyle(KCardPress())
                    .accessibilityLabel("Start \(preset) minute timer")
                }
            }
            .frame(maxWidth: 420)
        }
        .transition(.blurReplace)
    }
}
