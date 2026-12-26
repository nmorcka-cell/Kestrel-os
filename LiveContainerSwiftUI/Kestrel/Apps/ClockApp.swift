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
                                Text(Self.offset(zone)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(TimeText.time(context.date, use24h: use24h, zone: zone))
                                .font(.system(size: 40, weight: .light, design: .rounded))
                                .monospacedDigit()
                        }
                    }
                    .onDelete { store.cities.remove(atOffsets: $0); store.save() }
                }
            }
            .navigationTitle("World Clock")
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

    static func offset(_ zone: TimeZone) -> String {
        let diff = (zone.secondsFromGMT() - TimeZone.current.secondsFromGMT()) / 3600
        if diff == 0 { return "Same time" }
        return diff > 0 ? "\(diff) hours ahead" : "\(-diff) hours behind"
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
                        .onTapGesture { editing = alarm }
                        Spacer()
                        Toggle("", isOn: $alarm.on).labelsHidden()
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
    @State private var start: Date?
    @State private var stored: TimeInterval = 0
    @State private var laps: [TimeInterval] = []

    private func elapsed(at date: Date) -> TimeInterval {
        stored + (start.map { date.timeIntervalSince($0) } ?? 0)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.03)) { context in
            VStack(spacing: 24) {
                Spacer()
                Text(TimeText.duration(elapsed(at: context.date), hundredths: true))
                    .font(.system(size: 80, weight: .thin, design: .rounded))
                    .monospacedDigit()
                HStack(spacing: 40) {
                    Button(start == nil ? "Reset" : "Lap") {
                        if start == nil { stored = 0; laps = [] } else { laps.insert(elapsed(at: Date()), at: 0) }
                    }
                    .buttonStyle(.glass)
                    .controlSize(.extraLarge)
                    Button(start == nil ? "Start" : "Stop") {
                        if let s = start { stored += Date().timeIntervalSince(s); start = nil } else { start = Date() }
                    }
                    .buttonStyle(.glassProminent)
                    .tint(start == nil ? .green : .red)
                    .controlSize(.extraLarge)
                }
                List(Array(laps.enumerated()), id: \.offset) { i, lap in
                    HStack {
                        Text("Lap \(laps.count - i)")
                        Spacer()
                        Text(TimeText.duration(lap, hundredths: true)).monospacedDigit()
                    }
                }
                .frame(maxHeight: 260)
            }
            .padding()
        }
    }
}

@available(iOS 26.0, *)
private struct KTimerTab: View {
    @State private var minutes = 5
    @State private var seconds = 0
    @State private var endDate: Date?
    @State private var pausedLeft: TimeInterval?
    @State private var total: TimeInterval = 300
    @State private var timerID = UUID()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let left = endDate.map { max(0, $0.timeIntervalSince(context.date)) } ?? pausedLeft
            VStack(spacing: 28) {
                Spacer()
                if let left {
                    ZStack {
                        Circle().stroke(.secondary.opacity(0.2), lineWidth: 10)
                        Circle()
                            .trim(from: 0, to: total > 0 ? left / total : 0)
                            .stroke(Color.orange, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text(TimeText.duration(left, hundredths: false))
                            .font(.system(size: 64, weight: .thin, design: .rounded))
                            .monospacedDigit()
                    }
                    .frame(width: 280, height: 280)
                    .onChange(of: left <= 0) { _, done in
                        if done && endDate != nil { finish() }
                    }
                } else {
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
                }
                HStack(spacing: 40) {
                    Button("Cancel") { cancel() }
                        .buttonStyle(.glass)
                        .controlSize(.extraLarge)
                        .disabled(left == nil)
                    Button(endDate == nil ? (pausedLeft == nil ? "Start" : "Resume") : "Pause") { startOrPause() }
                        .buttonStyle(.glassProminent)
                        .tint(endDate == nil ? .green : .orange)
                        .controlSize(.extraLarge)
                }
                Spacer()
            }
            .padding()
        }
    }

    private func startOrPause() {
        if let end = endDate {
            pausedLeft = max(0, end.timeIntervalSinceNow)
            endDate = nil
            KLocalAlerts.cancel(id: "timer." + timerID.uuidString)
        } else {
            let length = pausedLeft ?? TimeInterval(minutes * 60 + seconds)
            guard length > 0 else { return }
            if pausedLeft == nil { total = length }
            pausedLeft = nil
            endDate = Date().addingTimeInterval(length)
            KLocalAlerts.schedule(id: "timer." + timerID.uuidString, title: "Timer", body: "Your timer is done.", at: endDate!)
        }
    }

    private func cancel() {
        KLocalAlerts.cancel(id: "timer." + timerID.uuidString)
        endDate = nil
        pausedLeft = nil
    }

    private func finish() {
        endDate = nil
        pausedLeft = nil
        KNotificationStore.shared.post(.clock, title: "Timer", body: "Your timer is done.")
    }
}
