import SwiftUI
import PhotosUI
import PencilKit

@available(iOS 26.0, *)
struct KJournalEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var journal: String = "Journal"
    var date = Date()
    var text = ""
    var mood = 2
    var photo: String?
    var drawing: Data?
}

/// Journal: entries with a mood, a photo and a drawing, kept in several
/// journals, with insights for the month.
@available(iOS 26.0, *)
struct KJournalApp: View {
    @State private var entries: [KJournalEntry] = KStore.load([KJournalEntry].self, from: "journal.json") ?? []
    @State private var journals: [String] = KStore.load([String].self, from: "journals.json") ?? ["Journal"]
    @State private var journal = "Journal"
    @State private var editing: KJournalEntry?
    @State private var askingName = false
    @State private var newName = ""

    static let moods = ["😞", "😕", "😐", "🙂", "😄"]

    private var shown: [KJournalEntry] { entries.filter { $0.journal == journal }.sorted { $0.date > $1.date } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    insights
                }
                ForEach(shown) { entry in
                    Button { editing = entry } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Text(Self.moods[min(max(entry.mood, 0), 4)]).font(.largeTitle)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.date, format: .dateTime.weekday(.wide).month().day()).font(.headline)
                                Text(entry.text.isEmpty ? "No words yet" : entry.text).lineLimit(3).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let file = entry.photo, let image = UIImage(contentsOfFile: KStore.folder("Journal").appendingPathComponent(file).path)?.preparingThumbnail(of: CGSize(width: 120, height: 120)) {
                                Image(uiImage: image).resizable().scaledToFill().frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { offsets in
                    let ids = offsets.map { shown[$0].id }
                    entries.removeAll { ids.contains($0.id) }
                    save()
                }
            }
            .overlay {
                if shown.isEmpty {
                    ContentUnavailableView {
                        Label("Start Your Journal", systemImage: "book.closed")
                    } description: {
                        Text("Write a few words, pick a mood, and add a photo or drawing.")
                    } actions: {
                        Button("New Entry") { editing = KJournalEntry(journal: journal) }.buttonStyle(.glassProminent)
                    }
                    .padding(.top, 100)
                }
            }
            .navigationTitle(journal)
            .kPage()
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Menu {
                        Picker("Journal", selection: $journal) {
                            ForEach(journals, id: \.self) { Text($0).tag($0) }
                        }
                        Button("New Journal", systemImage: "plus") { askingName = true }
                    } label: {
                        Label(journal, systemImage: "book.closed").labelStyle(.titleAndIcon)
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("New Entry", systemImage: "square.and.pencil") {
                        editing = KJournalEntry(journal: journal)
                    }
                }
            }
            .sheet(item: $editing) { entry in
                KJournalEditor(entry: entry) { saved in
                    if let i = entries.firstIndex(where: { $0.id == saved.id }) { entries[i] = saved } else { entries.append(saved) }
                    save()
                }
            }
            .alert("New Journal", isPresented: $askingName) {
                TextField("Name", text: $newName)
                Button("Create") {
                    if !newName.isEmpty, !journals.contains(newName) { journals.append(newName); journal = newName; save() }
                    newName = ""
                }
                Button("Cancel", role: .cancel) { newName = "" }
            }
        }
    }

    private var insights: some View {
        let month = shown.filter { Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) }
        let streak = streakDays()
        return HStack(spacing: 20) {
            stat("\(month.count)", "entries this month")
            stat("\(streak)", streak == 1 ? "day streak" : "days streak")
            stat(month.isEmpty ? "–" : Self.moods[min(4, month.map(\.mood).reduce(0, +) / month.count)], "usual mood")
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack {
            Text(value).font(.system(.title, design: .rounded, weight: .bold)).contentTransition(.numericText())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func streakDays() -> Int {
        let cal = Calendar.current
        var day = Date()
        var count = 0
        while shown.contains(where: { cal.isDate($0.date, inSameDayAs: day) }) {
            count += 1
            day = cal.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    private func save() {
        KStore.save(entries, to: "journal.json")
        KStore.save(journals, to: "journals.json")
    }
}

@available(iOS 26.0, *)
private struct KJournalEditor: View {
    @State var entry: KJournalEntry
    let save: (KJournalEntry) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var pick: PhotosPickerItem?
    @State private var drawing = PKDrawingHolder()

    var body: some View {
        NavigationStack {
            Form {
                Section("How are you feeling?") {
                    HStack {
                        ForEach(KJournalApp.moods.indices, id: \.self) { i in
                            Button { withAnimation(.bouncy) { entry.mood = i } } label: {
                                Text(KJournalApp.moods[i])
                                    .font(.largeTitle)
                                    .scaleEffect(entry.mood == i ? 1.15 : 0.9)
                                    .opacity(entry.mood == i ? 1 : 0.45)
                                    .frame(maxWidth: .infinity, minHeight: 56)
                                    .background(.tint.opacity(entry.mood == i ? 0.18 : 0), in: .rect(cornerRadius: 16))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(entry.mood == i ? .isSelected : [])
                        }
                    }
                }
                Section {
                    DatePicker("Date", selection: $entry.date)
                    TextEditor(text: $entry.text).frame(minHeight: 180)
                }
                Section("Photo") {
                    PhotosPicker(selection: $pick, matching: .images) {
                        Label(entry.photo == nil ? "Add a Photo" : "Change Photo", systemImage: "photo")
                    }
                    if let file = entry.photo, let image = UIImage(contentsOfFile: KStore.folder("Journal").appendingPathComponent(file).path) {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 220)
                    }
                }
                Section("Drawing") {
                    KCanvas(drawing: $drawing.value).frame(height: 240)
                }
            }
            .navigationTitle("Entry")
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let data = entry.drawing, let saved = try? PKDrawing(data: data) { drawing.value = saved }
            }
            .onChange(of: pick) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        let url = KStore.uniqueURL(in: KStore.folder("Journal"), name: "photo.jpg")
                        try? data.write(to: url)
                        entry.photo = url.lastPathComponent
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        entry.drawing = drawing.value.strokes.isEmpty ? nil : drawing.value.dataRepresentation()
                        save(entry)
                        dismiss()
                    }
                }
            }
        }
    }
}

@available(iOS 26.0, *)
struct PKDrawingHolder {
    var value = PKDrawing()
}
