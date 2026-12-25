import SwiftUI

@available(iOS 26.0, *)
struct Note: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var body: String
    var updated: Date
}

@available(iOS 26.0, *)
struct NotesApp: View {
    @AppStorage("app.notes") private var storedNotes = Data()
    @State private var notes: [Note] = []
    @State private var loaded = false
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach($notes) { $note in
                    if search.isEmpty || note.title.localizedCaseInsensitiveContains(search) || note.body.localizedCaseInsensitiveContains(search) {
                        NavigationLink {
                            NoteEditor(note: $note)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(note.title.isEmpty ? "New Note" : note.title)
                                    .font(.headline)
                                    .lineLimit(1)
                                HStack(spacing: 6) {
                                    Text(note.updated, format: .dateTime.month(.abbreviated).day().hour().minute())
                                    Text(note.body.isEmpty ? "No text" : note.body)
                                        .lineLimit(1)
                                }
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
                .onDelete { offsets in notes.remove(atOffsets: offsets) }
            }
            .overlay {
                if notes.isEmpty {
                    ContentUnavailableView("No Notes", systemImage: "note.text", description: Text("Tap the pencil to write one."))
                }
            }
            .searchable(text: $search)
            .navigationTitle("Notes")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        withAnimation {
                            notes.insert(Note(title: "", body: "", updated: Date()), at: 0)
                        }
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
        }
        .onAppear(perform: load)
        .onChange(of: notes) { _, newValue in
            guard loaded else { return }
            storedNotes = (try? JSONEncoder().encode(newValue)) ?? Data()
        }
    }

    private func load() {
        guard !loaded else { return }
        if let decoded = try? JSONDecoder().decode([Note].self, from: storedNotes) {
            notes = decoded
        } else {
            notes = [Note(title: "Welcome to Notes",
                          body: "Everything you write here is saved on this device, even after you close the app.",
                          updated: Date())]
        }
        loaded = true
    }
}

@available(iOS 26.0, *)
struct NoteEditor: View {
    @Binding var note: Note

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Title", text: $note.title)
                .font(.title.bold())
            Text(note.updated, format: .dateTime.weekday().month().day().hour().minute())
                .font(.caption)
                .foregroundStyle(.secondary)
            TextEditor(text: $note.body)
                .font(.body)
                .scrollContentBackground(.hidden)
        }
        .padding()
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: note.title) { _, _ in note.updated = Date() }
        .onChange(of: note.body) { _, _ in note.updated = Date() }
    }
}
