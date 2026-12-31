// Modified for Kestrel OS V2 on 2026-12-31.
import SwiftUI

/// Spotlight: one search for Kestrel apps, settings, notes, reminders,
/// files, math and the web.
@available(iOS 26.0, *)
struct KSpotlightView: View {
    @EnvironmentObject private var os: OSState
    @ObservedObject private var recents = KRecents.shared
    @State private var query = ""
    @FocusState private var focused: Bool

    private var q: String { query.trimmingCharacters(in: .whitespaces) }

    private var apps: [AppID] {
        let all = AppID.allCases.filter { $0 != .apps }
        if q.isEmpty { return Array((recents.apps + all).uniqued().prefix(8)) }
        let lower = q.lowercased()
        return all.filter { $0.name.lowercased().contains(lower) || $0.category.lowercased().contains(lower) }
    }

    private struct Action: Identifiable {
        let id: String
        let title: String
        let symbol: String
        let run: () -> Void
    }

    private var actions: [Action] {
        let lower = q.lowercased()
        let all: [Action] = [
            Action(id: "note", title: "New Note", symbol: "square.and.pencil") { os.open(.notes, payload: "new", newWindow: true) },
            Action(id: "reminder", title: "New Reminder", symbol: "checklist") { os.open(.reminders, payload: "new", newWindow: true) },
            Action(id: "timer", title: "Start a Timer", symbol: "timer") { os.open(.clock, payload: "timer", newWindow: true) },
            Action(id: "alarm", title: "Set an Alarm", symbol: "alarm") { os.open(.clock, payload: "alarm", newWindow: true) },
            Action(id: "memo", title: "Record a Voice Memo", symbol: "waveform") { os.open(.memos, payload: "record", newWindow: true) },
            Action(id: "lock", title: "Lock Screen", symbol: "lock.fill") { os.lock() },
            Action(id: "wallpaper", title: "Change Wallpaper", symbol: "photo") { os.open(.settings, payload: "wallpaper") },
            Action(id: "battery", title: "Battery", symbol: "battery.75percent") { os.open(.settings, payload: "battery") },
            Action(id: "screentime", title: "Screen Time", symbol: "hourglass") { os.open(.settings, payload: "screentime") },
            Action(id: "focus", title: "Focus", symbol: "moon.fill") { os.open(.settings, payload: "focus") },
            Action(id: "controlcenter", title: "Control Center", symbol: "switch.2") { os.toggleControlCenter(true) },
            Action(id: "library", title: "App Library", symbol: "square.grid.3x3.square") { os.toggleAppLibrary(true) },
            Action(id: "windows", title: "Show All Windows", symbol: "rectangle.3.group") { os.toggleExpose() }
        ]
        guard !lower.isEmpty else { return [] }
        let web = KWebPin.all().filter { $0.title.localizedCaseInsensitiveContains(q) }.map { pin in
            Action(id: pin.homeID, title: pin.title, symbol: pin.symbol) {
                KestrelHomeApps.open(pin.homeID)
            }
        }
        return web + all.filter { $0.title.lowercased().contains(lower) }
    }

    private var notes: [KNoteDoc] {
        guard q.count >= 2 else { return [] }
        return Array(KNotesStore.shared.search(q).prefix(5))
    }

    private var reminders: [KReminder] {
        guard q.count >= 2 else { return [] }
        let lower = q.lowercased()
        return Array(KReminderStore.shared.items.filter { $0.title.lowercased().contains(lower) }.prefix(4))
    }

    private var files: [URL] {
        guard q.count >= 2 else { return [] }
        return Array(KFileSearch.find(q).prefix(5))
    }

    private var mathAnswer: String? {
        guard q.rangeOfCharacter(from: CharacterSet(charactersIn: "+-*/×÷^%()")) != nil,
              let value = KMath.evaluate(q) else { return nil }
        return KMath.format(value)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
                .onTapGesture { os.toggleSearch(false) }

            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                    TextField("Search", text: $query)
                        .focused($focused)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        .onSubmit(openFirst)
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.title3)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .kestrelGlass(Capsule())

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if let mathAnswer {
                            section("Calculator") {
                                Button {
                                    UIPasteboard.general.string = mathAnswer
                                } label: {
                                    HStack {
                                        Text("= \(mathAnswer)").font(.title.weight(.semibold)).monospacedDigit()
                                        Spacer()
                                        Image(systemName: "doc.on.doc")
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if !apps.isEmpty {
                            section(q.isEmpty ? "Siri Suggestions" : "Apps") {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 12)], spacing: 14) {
                                    ForEach(apps) { app in
                                        Button { os.open(app) } label: {
                                            VStack(spacing: 6) {
                                                AppIcon(app: app, size: 54)
                                                Text(app.name).font(.caption).lineLimit(1)
                                            }
                                        }
                                        .buttonStyle(PressableStyle())
                                    }
                                }
                            }
                        }

                        if !actions.isEmpty {
                            section("Actions") {
                                ForEach(actions) { action in
                                    row(action.title, symbol: action.symbol) { action.run() }
                                }
                            }
                        }

                        if !notes.isEmpty {
                            section("Notes") {
                                ForEach(notes) { note in
                                    row(note.title, symbol: "note.text", detail: note.preview) {
                                        os.open(.notes, payload: "note:" + note.id.uuidString, newWindow: true)
                                    }
                                }
                            }
                        }

                        if !reminders.isEmpty {
                            section("Reminders") {
                                ForEach(reminders) { item in
                                    row(item.title, symbol: item.done ? "checkmark.circle.fill" : "circle") {
                                        os.open(.reminders)
                                    }
                                }
                            }
                        }

                        if !files.isEmpty {
                            section("Files") {
                                ForEach(files, id: \.self) { url in
                                    row(url.lastPathComponent, symbol: KFileKind.symbol(for: url)) {
                                        KFileKind.open(url, os: os)
                                    }
                                }
                            }
                        }

                        if !q.isEmpty {
                            section("Search the Web") {
                                row("Search for \u{201C}\(q)\u{201D}", symbol: "safari") {
                                    os.open(.browser, payload: KBrowserSearch.url(for: q), newWindow: true)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 30)
                }
            }
            .frame(maxWidth: 640)
            .padding(.horizontal, 20)
            .padding(.top, 60)
        }
        .foregroundStyle(.primary)
        .onAppear { focused = true }
    }

    private func openFirst() {
        if let action = actions.first { action.run(); return }
        if let app = apps.first, !q.isEmpty { os.open(app); return }
        if !q.isEmpty { os.open(.browser, payload: KBrowserSearch.url(for: q), newWindow: true) }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.caption.weight(.bold)).textCase(.uppercase).foregroundStyle(.secondary)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kestrelGlass(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func row(_ title: String, symbol: String, detail: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).lineLimit(1)
                    if let detail, !detail.isEmpty {
                        Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension Sequence where Element: Hashable {
    /// The elements in order, each kept once.
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
