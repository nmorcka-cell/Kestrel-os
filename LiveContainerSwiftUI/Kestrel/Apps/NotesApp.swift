import SwiftUI
import PencilKit
import UniformTypeIdentifiers

/// One note.
@available(iOS 26.0, *)
struct KNoteDoc: Identifiable, Codable, Equatable {
    var id = UUID()
    var body: String = ""
    var folder: String = "Notes"
    var pinned = false
    var modified = Date()
    var drawing: Data?

    var title: String {
        let first = body.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) ?? ""
        let trimmed = first.trimmingCharacters(in: CharacterSet(charactersIn: "# ").union(.whitespaces))
        return trimmed.isEmpty ? (drawing == nil ? "New Note" : "Drawing") : trimmed
    }

    var preview: String {
        body.split(separator: "\n", omittingEmptySubsequences: true).dropFirst().first.map(String.init) ?? ""
    }
}

@available(iOS 26.0, *)
@MainActor
final class KNotesStore: ObservableObject {
    static let shared = KNotesStore()
    @Published var notes: [KNoteDoc] = []
    @Published var folders: [String] = ["Notes"]

    private init() {
        notes = KStore.load([KNoteDoc].self, from: "notes.json") ?? []
        folders = KStore.load([String].self, from: "notes-folders.json") ?? ["Notes"]
        sort()
    }

    func sort() {
        notes.sort { a, b in
            if a.pinned != b.pinned { return a.pinned }
            return a.modified > b.modified
        }
    }

    func save() {
        KStore.save(notes, to: "notes.json")
        KStore.save(folders, to: "notes-folders.json")
    }

    @discardableResult
    func create(in folder: String = "Notes", body: String = "") -> KNoteDoc {
        let note = KNoteDoc(body: body, folder: folder)
        notes.insert(note, at: 0)
        save()
        return note
    }

    func update(_ note: KNoteDoc) {
        guard let i = notes.firstIndex(where: { $0.id == note.id }) else { return }
        var changed = note
        changed.modified = Date()
        notes[i] = changed
        save()
    }

    func delete(_ id: UUID) {
        notes.removeAll { $0.id == id }
        save()
    }

    func search(_ text: String) -> [KNoteDoc] {
        notes.filter { $0.body.localizedCaseInsensitiveContains(text) }
    }

    func addFolder(_ name: String) {
        let clean = name.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty, !folders.contains(clean) else { return }
        folders.append(clean)
        save()
    }

    /// Writes a note as a Markdown file, for sharing or Files.
    func markdownFile(for note: KNoteDoc) -> URL {
        let safe = note.title.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safe).md")
        try? note.body.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

@available(iOS 26.0, *)
struct KNotesApp: View {
    @Environment(\.kPayload) private var payload
    @ObservedObject private var store = KNotesStore.shared
    @State private var folder: String? = "Notes"
    @State private var selection: UUID?
    @State private var search = ""
    @State private var importing = false
    @State private var newFolder = ""
    @State private var askingFolder = false
    @State private var handledPayload = false

    private var shown: [KNoteDoc] {
        store.notes.filter { note in
            (search.isEmpty ? note.folder == (folder ?? "Notes") : true)
                && (search.isEmpty || note.body.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $folder) {
                Section("Folders") {
                    ForEach(store.folders, id: \.self) { name in
                        Label {
                            HStack {
                                Text(name)
                                Spacer()
                                Text("\(store.notes.filter { $0.folder == name }.count)").foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "folder").foregroundStyle(.yellow)
                        }
                        .tag(name)
                    }
                }
            }
            .navigationTitle("Notes")
            .kPage()
            .toolbar {
                ToolbarItem {
                    Button("New Folder", systemImage: "folder.badge.plus") { askingFolder = true }
                }
            }
            .alert("New Folder", isPresented: $askingFolder) {
                TextField("Name", text: $newFolder)
                Button("Create") { store.addFolder(newFolder); newFolder = "" }
                Button("Cancel", role: .cancel) { newFolder = "" }
            }
        } content: {
            List(selection: $selection) {
                ForEach(shown) { note in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            if note.pinned { Image(systemName: "pin.fill").foregroundStyle(.orange).font(.caption) }
                            Text(note.title).font(.headline).lineLimit(1)
                        }
                        HStack {
                            Text(note.modified, format: .dateTime.month(.abbreviated).day())
                            Text(note.preview).lineLimit(1)
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                    .tag(note.id)
                    .contextMenu {
                        Button(note.pinned ? "Unpin" : "Pin", systemImage: "pin") {
                            var n = note; n.pinned.toggle(); store.update(n); store.sort()
                        }
                        Menu("Move to", systemImage: "folder") {
                            ForEach(store.folders, id: \.self) { name in
                                Button(name) { var n = note; n.folder = name; store.update(n) }
                            }
                        }
                        ShareLink(item: store.markdownFile(for: note)) { Label("Export Markdown", systemImage: "square.and.arrow.up") }
                        Button("Delete", systemImage: "trash", role: .destructive) { store.delete(note.id) }
                    }
                }
                .onDelete { offsets in
                    for i in offsets { store.delete(shown[i].id) }
                }
            }
            .searchable(text: $search)
            .navigationTitle(search.isEmpty ? (folder ?? "Notes") : "Search")
            .kPage()
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New Note", systemImage: "square.and.pencil") {
                        selection = store.create(in: folder ?? "Notes").id
                    }
                }
                ToolbarItem(placement: .secondaryAction) {
                    Button("Import Markdown", systemImage: "square.and.arrow.down") { importing = true }
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, UTType(filenameExtension: "md") ?? .plainText], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                for url in urls {
                    let scoped = url.startAccessingSecurityScopedResource()
                    if let text = try? String(contentsOf: url, encoding: .utf8) {
                        store.create(in: folder ?? "Notes", body: text)
                    }
                    if scoped { url.stopAccessingSecurityScopedResource() }
                }
            }
        } detail: {
            if let id = selection, store.notes.contains(where: { $0.id == id }) {
                KNoteEditor(noteID: id)
                    .id(id)
            } else {
                ContentUnavailableView("No Note Selected", systemImage: "note.text", description: Text("Pick a note, or tap the pencil to start one."))
            }
        }
        .onAppear(perform: handlePayload)
    }

    private func handlePayload() {
        guard !handledPayload, let payload else { return }
        handledPayload = true
        if payload == "new" {
            selection = store.create().id
        } else if payload.hasPrefix("note:"), let id = UUID(uuidString: String(payload.dropFirst(5))) {
            selection = id
            folder = store.notes.first { $0.id == id }?.folder
        }
    }
}

@available(iOS 26.0, *)
struct KNoteEditor: View {
    let noteID: UUID
    @ObservedObject private var store = KNotesStore.shared
    @State private var text = ""
    @State private var drawing = PKDrawing()
    @State private var showDrawing = false
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 0) {
            TextEditor(text: $text)
                .font(.body)
                .padding(.horizontal, 12)
            if showDrawing {
                Divider()
                KCanvas(drawing: $drawing)
                    .frame(minHeight: 260)
                    .background(Color(.secondarySystemBackground))
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Checklist", systemImage: "checklist") { text += (text.hasSuffix("\n") || text.isEmpty ? "" : "\n") + "- [ ] " }
                Button("Heading", systemImage: "textformat.size") { text += (text.isEmpty ? "" : "\n") + "# " }
                Button(showDrawing ? "Hide Drawing" : "Draw", systemImage: "pencil.tip.crop.circle") {
                    withAnimation { showDrawing.toggle() }
                }
                if let note = store.notes.first(where: { $0.id == noteID }) {
                    ShareLink(item: store.markdownFile(for: note))
                }
            }
        }
        .onAppear {
            guard !loaded, let note = store.notes.first(where: { $0.id == noteID }) else { return }
            loaded = true
            text = note.body
            if let data = note.drawing, let saved = try? PKDrawing(data: data) {
                drawing = saved
                showDrawing = true
            }
        }
        .onChange(of: text) { _, _ in save() }
        .onChange(of: drawing) { _, _ in save() }
    }

    private func save() {
        guard loaded, var note = store.notes.first(where: { $0.id == noteID }) else { return }
        note.body = text
        note.drawing = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
        store.update(note)
    }
}

/// A PencilKit canvas for Apple Pencil and finger drawing.
@available(iOS 26.0, *)
struct KCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing

    func makeUIView(context: Context) -> PKCanvasView {
        let view = PKCanvasView()
        view.drawing = drawing
        view.drawingPolicy = .anyInput
        view.backgroundColor = .clear
        view.delegate = context.coordinator
        context.coordinator.picker.setVisible(true, forFirstResponder: view)
        context.coordinator.picker.addObserver(view)
        DispatchQueue.main.async { view.becomeFirstResponder() }
        return view
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        if view.drawing != drawing { view.drawing = drawing }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        let parent: KCanvas
        let picker = PKToolPicker()
        init(_ parent: KCanvas) { self.parent = parent }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.drawing = canvasView.drawing
        }
    }
}
