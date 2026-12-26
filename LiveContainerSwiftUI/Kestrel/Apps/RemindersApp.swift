import SwiftUI

@available(iOS 26.0, *)
struct KReminder: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var list: String = "Reminders"
    var due: Date?
    var done = false
    var flagged = false
    var created = Date()

    /// The section it is sorted into, guessed from its words, like the
    /// automatic sections of iOS 26 Reminders.
    var category: String {
        let t = title.lowercased()
        let groups: [(String, [String])] = [
            ("Groceries", ["milk", "eggs", "bread", "buy", "grocer", "apples", "cheese", "store", "snack"]),
            ("Errands", ["pick up", "drop off", "return", "mail", "post office", "bank", "gas", "car"]),
            ("School & Work", ["homework", "essay", "study", "test", "exam", "email", "meeting", "project", "report"]),
            ("Home", ["clean", "laundry", "dishes", "trash", "room", "vacuum", "water the"]),
            ("Calls & Messages", ["call", "text", "message", "reply", "ask"])
        ]
        for (name, words) in groups where words.contains(where: { t.contains($0) }) {
            return name
        }
        return "Other"
    }
}

@available(iOS 26.0, *)
@MainActor
final class KReminderStore: ObservableObject {
    static let shared = KReminderStore()
    @Published var items: [KReminder] = []
    @Published var lists: [String] = ["Reminders"]

    private init() {
        items = KStore.load([KReminder].self, from: "reminders.json") ?? []
        lists = KStore.load([String].self, from: "reminder-lists.json") ?? ["Reminders"]
    }

    func save() {
        KStore.save(items, to: "reminders.json")
        KStore.save(lists, to: "reminder-lists.json")
    }

    func add(_ title: String, list: String, due: Date?) {
        let clean = title.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return }
        let item = KReminder(title: clean, list: list, due: due)
        items.insert(item, at: 0)
        if let due {
            KLocalAlerts.schedule(id: "reminder." + item.id.uuidString, title: "Reminder", body: clean, at: due)
        }
        save()
    }

    func toggle(_ item: KReminder) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[i].done.toggle()
        if items[i].done { KLocalAlerts.cancel(id: "reminder." + item.id.uuidString) }
        save()
    }

    func toggleFlag(_ item: KReminder) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[i].flagged.toggle()
        save()
    }

    func delete(_ item: KReminder) {
        KLocalAlerts.cancel(id: "reminder." + item.id.uuidString)
        items.removeAll { $0.id == item.id }
        save()
    }

    func addList(_ name: String) {
        let clean = name.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty, !lists.contains(clean) else { return }
        lists.append(clean)
        save()
    }
}

@available(iOS 26.0, *)
struct KRemindersApp: View {
    @Environment(\.kPayload) private var payload
    @ObservedObject private var store = KReminderStore.shared
    @State private var filter = "today"
    @State private var column: NavigationSplitViewColumn = .sidebar
    @State private var newTitle = ""
    @State private var newDue = Date().addingTimeInterval(3600)
    @State private var hasDue = false
    @State private var grouped = true
    @State private var askingList = false
    @State private var listName = ""
    @FocusState private var typing: Bool

    private var shown: [KReminder] {
        items(in: filter)
    }

    private func items(in filter: String, _ cal: Calendar = .current) -> [KReminder] {
        switch filter {
        case "today": return store.items.filter { !$0.done && ($0.due.map { cal.isDateInToday($0) || $0 < Date() } ?? false) }
        case "scheduled": return store.items.filter { !$0.done && $0.due != nil }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        case "flagged": return store.items.filter { !$0.done && $0.flagged }
        case "all": return store.items.filter { !$0.done }
        case "done": return store.items.filter { $0.done }
        default: return store.items.filter { $0.list == filter && !$0.done }
        }
    }

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $column) {
            List(selection: Binding(get: { filter }, set: { filter = $0 ?? "today" })) {
                Section {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                        smart("today", "Today", "calendar", .blue)
                        smart("scheduled", "Scheduled", "calendar.badge.clock", .red)
                        smart("flagged", "Flagged", "flag.fill", .orange)
                        smart("all", "All", "tray.fill", .gray)
                    }
                    smart("done", "Completed", "checkmark", .green)
                }
                .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                Section("My Lists") {
                    ForEach(store.lists, id: \.self) { list in
                        Label {
                            Text(list)
                        } icon: {
                            KSymbolTile(symbol: "list.bullet", color: .orange)
                        }
                        .badge(items(in: list).count)
                        .tag(list)
                    }
                }
            }
            .navigationTitle("Reminders")
            .kPage()
            .toolbar {
                ToolbarItem { Button("Add List", systemImage: "plus") { askingList = true } }
            }
            .alert("New List", isPresented: $askingList) {
                TextField("Name", text: $listName)
                Button("Add") { store.addList(listName); listName = "" }
                Button("Cancel", role: .cancel) { listName = "" }
            }
        } detail: {
            List {
                Section {
                    HStack {
                        Image(systemName: "plus.circle.fill").foregroundStyle(Color.accentColor)
                        TextField("New Reminder", text: $newTitle)
                            .focused($typing)
                            .onSubmit(addTyped)
                    }
                    if typing || !newTitle.isEmpty {
                        Toggle("Remind me", isOn: $hasDue)
                        if hasDue {
                            DatePicker("When", selection: $newDue)
                        }
                    }
                }
                if grouped && filter != "done" {
                    let sections = Dictionary(grouping: shown, by: { $0.category })
                    ForEach(sections.keys.sorted(), id: \.self) { key in
                        Section(key) {
                            ForEach(sections[key] ?? []) { row($0) }
                        }
                    }
                } else {
                    ForEach(shown) { row($0) }
                }
            }
            .overlay {
                if shown.isEmpty && !typing && newTitle.isEmpty {
                    ContentUnavailableView(filter == "done" ? "Nothing Completed Yet" : "All Clear", systemImage: "checkmark.circle",
                                           description: Text(filter == "done" ? "Reminders you check off show here." : "Type a reminder above to add one."))
                }
            }
            .navigationTitle(title)
            .kPage()
            .toolbar {
                ToolbarItem {
                    Toggle(isOn: $grouped) { Label("Sections", systemImage: "square.grid.3x1.below.line.grid.1x2") }
                }
            }
        }
        .onAppear {
            if payload == "new" { typing = true }
        }
    }

    private var title: String {
        switch filter {
        case "today": return "Today"
        case "scheduled": return "Scheduled"
        case "flagged": return "Flagged"
        case "all": return "All"
        case "done": return "Completed"
        default: return filter
        }
    }

    private func smart(_ tag: String, _ name: String, _ symbol: String, _ color: Color) -> some View {
        let isPicked = filter == tag
        return Button {
            withAnimation(.snappy) { filter = tag }
            column = .detail
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: symbol)
                        .font(.subheadline.bold())
                        .foregroundStyle(isPicked ? color : .white)
                        .frame(width: 32, height: 32)
                        .background(isPicked ? AnyShapeStyle(.white) : AnyShapeStyle(color.gradient), in: .circle)
                    Spacer()
                    Text("\(items(in: tag).count)")
                        .font(.title2.bold())
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isPicked ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isPicked ? .white : .primary)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isPicked ? AnyShapeStyle(color.gradient) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 20))
            .kCard(radius: 20, padding: nil)
        }
        .buttonStyle(KCardPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func addTyped() {
        let list = store.lists.contains(filter) ? filter : "Reminders"
        store.add(newTitle, list: list, due: hasDue ? newDue : (filter == "today" ? Date() : nil))
        newTitle = ""
        hasDue = false
    }

    private func row(_ item: KReminder) -> some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.snappy) { store.toggle(item) }
            } label: {
                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.done ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 36, height: 36)
                    .contentShape(.circle)
            }
            .accessibilityLabel(item.done ? "Mark as not done" : "Mark as done")
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).strikethrough(item.done)
                if let due = item.due {
                    Text(due, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())
                        .font(.caption)
                        .foregroundStyle(due < Date() && !item.done ? .red : .secondary)
                }
            }
            Spacer()
            if item.flagged { Image(systemName: "flag.fill").foregroundStyle(.orange) }
        }
        .swipeActions {
            Button("Delete", role: .destructive) { store.delete(item) }
            Button("Flag") { store.toggleFlag(item) }.tint(.orange)
        }
    }
}
