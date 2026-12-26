import SwiftUI

@available(iOS 26.0, *)
struct KEvent: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var start: Date
    var end: Date
    var colorIndex = 0
    var notes = ""
    var alert = true

    static let palette: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink]
    var color: Color { KEvent.palette[colorIndex % KEvent.palette.count] }
}

@available(iOS 26.0, *)
@MainActor
final class KEventStore: ObservableObject {
    static let shared = KEventStore()
    @Published var events: [KEvent] = []

    private init() {
        events = KStore.load([KEvent].self, from: "events.json") ?? []
    }

    func save() {
        events.sort { $0.start < $1.start }
        KStore.save(events, to: "events.json")
    }

    func upsert(_ event: KEvent) {
        if let i = events.firstIndex(where: { $0.id == event.id }) { events[i] = event } else { events.append(event) }
        KLocalAlerts.cancel(id: "event." + event.id.uuidString)
        if event.alert, event.start > Date() {
            KLocalAlerts.schedule(id: "event." + event.id.uuidString, title: event.title,
                                  body: event.start.formatted(date: .omitted, time: .shortened), at: event.start.addingTimeInterval(-600))
        }
        save()
    }

    func delete(_ event: KEvent) {
        KLocalAlerts.cancel(id: "event." + event.id.uuidString)
        events.removeAll { $0.id == event.id }
        save()
    }

    func events(on day: Date) -> [KEvent] {
        events.filter { Calendar.current.isDate($0.start, inSameDayAs: day) }
    }

    func upcoming(limit: Int) -> [KEvent] {
        Array(events.filter { $0.end > Date() }.prefix(limit))
    }
}

@available(iOS 26.0, *)
struct KCalendarApp: View {
    @ObservedObject private var store = KEventStore.shared
    @State private var month = Date()
    @State private var selected = Date()
    @State private var editing: KEvent?
    @State private var isWide = false
    @State private var forward = true

    private var cal: Calendar { Calendar.current }

    var body: some View {
        NavigationStack {
            ScrollView {
                let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: 18)) : AnyLayout(VStackLayout(spacing: 18))
                layout {
                    monthGrid
                        .frame(maxWidth: isWide ? 560 : .infinity)
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(selected, format: .dateTime.weekday(.wide))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(cal.isDateInToday(selected) ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                            Text(selected, format: .dateTime.month(.wide).day()).font(.title.bold())
                        }
                        .accessibilityElement(children: .combine)
                        let todays = store.events(on: selected)
                        if todays.isEmpty {
                            Button { newEvent() } label: {
                                Label("Nothing planned. Add an event", systemImage: "plus.circle.fill")
                                    .font(.subheadline.weight(.medium))
                                    .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                                    .kCard(radius: 18, padding: 14)
                            }
                            .buttonStyle(KCardPress())
                        }
                        ForEach(todays) { event in
                            Button { editing = event } label: {
                                HStack(spacing: 12) {
                                    Capsule().fill(event.color.gradient).frame(width: 5, height: 38)
                                    VStack(alignment: .leading) {
                                        Text(event.title).font(.headline)
                                        Text("\(event.start.formatted(date: .omitted, time: .shortened)) – \(event.end.formatted(date: .omitted, time: .shortened))")
                                            .font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }
                                .padding(12)
                                .background(event.color.opacity(0.16), in: .rect(cornerRadius: 18))
                                .contentShape(.rect(cornerRadius: 18))
                            }
                            .buttonStyle(KCardPress())
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(20)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
            }
            .onGeometryChange(for: Bool.self) { $0.size.width > 720 } action: { isWide = $0 }
            .navigationTitle(Text(month, format: .dateTime.month(.wide).year()))
            .kPage()
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Previous", systemImage: "chevron.left") { shiftMonth(-1) }
                    Button("Today") {
                        forward = Date() > month
                        withAnimation(.snappy) { month = Date(); selected = Date() }
                    }
                    Button("Next", systemImage: "chevron.right") { shiftMonth(1) }
                    Button("New Event", systemImage: "plus") { newEvent() }
                }
            }
            .sheet(item: $editing) { event in
                KEventEditor(event: event)
            }
        }
    }

    private func newEvent() {
        let start = cal.date(bySettingHour: 9, minute: 0, second: 0, of: selected) ?? selected
        editing = KEvent(title: "", start: start, end: start.addingTimeInterval(3600))
    }

    private func shiftMonth(_ n: Int) {
        forward = n > 0
        withAnimation(.snappy) { month = cal.date(byAdding: .month, value: n, to: month) ?? month }
    }

    private var monthGrid: some View {
        let start = cal.date(from: cal.dateComponents([.year, .month], from: month)) ?? month
        let leading = (cal.component(.weekday, from: start) - cal.firstWeekday + 7) % 7
        let days = cal.range(of: .day, in: .month, for: month)?.count ?? 30
        let symbols = cal.veryShortStandaloneWeekdaySymbols
        let ordered = Array(symbols[(cal.firstWeekday - 1)...] + symbols[..<(cal.firstWeekday - 1)])
        return VStack(spacing: 8) {
            HStack {
                ForEach(Array(ordered.enumerated()), id: \.offset) { _, s in
                    Text(s).font(.caption.bold()).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                ForEach(0..<(leading + days), id: \.self) { i in
                    if i < leading {
                        Color.clear.frame(height: 44)
                    } else {
                        let day = cal.date(byAdding: .day, value: i - leading, to: start) ?? start
                        let isSelected = cal.isDate(day, inSameDayAs: selected)
                        let isToday = cal.isDateInToday(day)
                        Button { withAnimation(.snappy(duration: 0.2)) { selected = day } } label: {
                            VStack(spacing: 3) {
                                Text("\(i - leading + 1)")
                                    .font(.body.weight(isToday ? .bold : .regular))
                                    .foregroundStyle(isSelected ? .white : (isToday ? Color.red : .primary))
                                    .frame(width: 38, height: 38)
                                    .background {
                                        if isSelected { Circle().fill(isToday ? AnyShapeStyle(Color.red.gradient) : AnyShapeStyle(.tint)) }
                                    }
                                HStack(spacing: 2) {
                                    ForEach(store.events(on: day).prefix(3)) { e in
                                        Circle().fill(e.color).frame(width: 5, height: 5)
                                    }
                                }
                                .frame(height: 5)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .id(start)
        .transition(.asymmetric(insertion: .offset(x: forward ? 40 : -40).combined(with: .opacity), removal: .opacity))
        .kCard()
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) else { return }
            shiftMonth(value.translation.width < 0 ? 1 : -1)
        })
    }
}

@available(iOS 26.0, *)
struct KEventEditor: View {
    @State var event: KEvent
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = KEventStore.shared

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $event.title)
                DatePicker("Starts", selection: $event.start)
                DatePicker("Ends", selection: $event.end, in: event.start...)
                Toggle("Alert 10 minutes before", isOn: $event.alert)
                Picker("Color", selection: $event.colorIndex) {
                    ForEach(KEvent.palette.indices, id: \.self) { i in
                        Image(systemName: "circle.fill").foregroundStyle(KEvent.palette[i]).tag(i)
                    }
                }
                .pickerStyle(.segmented)
                Section("Notes") {
                    TextEditor(text: $event.notes).frame(minHeight: 80)
                }
                if store.events.contains(where: { $0.id == event.id }) {
                    Button("Delete Event", role: .destructive) {
                        store.delete(event)
                        dismiss()
                    }
                }
            }
            .navigationTitle(event.title.isEmpty ? "New Event" : event.title)
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if event.title.isEmpty { event.title = "New Event" }
                        store.upsert(event)
                        dismiss()
                    }
                }
            }
        }
    }
}
