import SwiftUI
import QuickLook
import UniformTypeIdentifiers

/// What kind of file something is, and which Kestrel app opens it.
@available(iOS 26.0, *)
enum KFileKind {
    static func type(_ url: URL) -> UTType? { UTType(filenameExtension: url.pathExtension.lowercased()) }

    static func isImage(_ url: URL) -> Bool { type(url)?.conforms(to: .image) ?? false }
    static func isAudio(_ url: URL) -> Bool { type(url)?.conforms(to: .audio) ?? false }
    static func isMovie(_ url: URL) -> Bool { type(url)?.conforms(to: .movie) ?? false }
    static func isPDF(_ url: URL) -> Bool { type(url)?.conforms(to: .pdf) ?? false }
    static func isText(_ url: URL) -> Bool { (type(url)?.conforms(to: .text) ?? false) || url.pathExtension.lowercased() == "md" || codeEndings.contains(url.pathExtension.lowercased()) }
    /// Text files that iPadOS doesn't know as text.
    private static let codeEndings: Set<String> = ["lua", "luau", "toml", "ini", "conf", "cfg", "log", "env", "rs", "go", "kt", "ts", "tsx", "jsx", "yml", "yaml", "css", "scss", "sql", "vue", "svelte", "gradle", "ps1", "bat", "diff", "patch"]
    static func isWeb(_ url: URL) -> Bool { type(url)?.conforms(to: .html) ?? false }

    static func symbol(for url: URL) -> String {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue { return "folder.fill" }
        if isImage(url) { return "photo" }
        if isAudio(url) { return "music.note" }
        if isMovie(url) { return "film" }
        if isPDF(url) { return "doc.richtext" }
        if isText(url) { return "doc.text" }
        if url.pathExtension.lowercased() == "ipa" { return "app.badge" }
        if url.pathExtension.lowercased() == "zip" { return "doc.zipper" }
        return "doc"
    }

    /// The Kestrel apps that can open a file, for Open With.
    static func openers(for url: URL) -> [AppID] {
        var apps: [AppID] = []
        if isImage(url) { apps += [.preview, .photos] }
        if isPDF(url) { apps.append(.preview) }
        if isAudio(url) { apps.append(.music) }
        if isMovie(url) { apps.append(.photos) }
        if isText(url) { apps += [.code, .notes] }
        if isWeb(url) { apps.append(.browser) }
        return apps
    }

    /// Opens a file in the first Kestrel app that can take it.
    @MainActor
    static func open(_ url: URL, with app: AppID? = nil, os: OSState) {
        guard let target = app ?? openers(for: url).first else {
            os.open(.files, payload: "reveal:" + url.path)
            return
        }
        switch target {
        case .music:
            Task { await KMusicPlayer.shared.importFiles([url]); os.open(.music) }
        case .photos:
            KPhotoLibrary.shared.importFile(url)
            os.open(.photos)
        case .notes:
            let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            let note = KNotesStore.shared.create(body: text)
            os.open(.notes, payload: "note:" + note.id.uuidString, newWindow: true)
        case .browser:
            os.open(.browser, payload: url.absoluteString, newWindow: true)
        default:
            os.open(target, payload: "file:" + url.path, newWindow: true)
        }
    }
}

/// Finds files by name in Kestrel Files, for Spotlight.
@available(iOS 26.0, *)
enum KFileSearch {
    static func find(_ text: String) -> [URL] {
        let root = KStore.folder("Files")
        guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { return [] }
        var found: [URL] = []
        for case let url as URL in walker where url.lastPathComponent.localizedCaseInsensitiveContains(text) {
            found.append(url)
            if found.count > 20 { break }
        }
        return found
    }
}

/// Custom folder colors and emoji, as Files on iOS 26 allows.
@available(iOS 26.0, *)
enum KFolderStyle {
    static let colors: [Color] = [.blue, .red, .orange, .yellow, .green, .teal, .purple, .pink, .gray]

    static func key(_ url: URL) -> String { "files.style." + url.path.replacingOccurrences(of: KStore.root.path, with: "") }

    static func color(_ url: URL) -> Color {
        colors[UserDefaults.standard.integer(forKey: key(url) + ".color") % colors.count]
    }

    static func emoji(_ url: URL) -> String? {
        let value = UserDefaults.standard.string(forKey: key(url) + ".emoji")
        return (value?.isEmpty ?? true) ? nil : value
    }
}

@available(iOS 26.0, *)
struct KFileItem: Identifiable, Hashable {
    let url: URL
    var id: URL { url }
    var isFolder: Bool
    var size: Int64
    var modified: Date
    var children: [KFileItem]?

    static func list(_ folder: URL, depth: Int = 0) -> [KFileItem] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        return urls.map { url in
            let values = try? url.resourceValues(forKeys: Set(keys))
            let isFolder = values?.isDirectory ?? false
            return KFileItem(url: url, isFolder: isFolder, size: Int64(values?.fileSize ?? 0),
                             modified: values?.contentModificationDate ?? Date(),
                             children: isFolder && depth < 6 ? list(url, depth: depth + 1) : nil)
        }
        .sorted { a, b in
            if a.isFolder != b.isFolder { return a.isFolder }
            return a.url.lastPathComponent.localizedStandardCompare(b.url.lastPathComponent) == .orderedAscending
        }
    }
}

@available(iOS 26.0, *)
struct KFilesApp: View {
    @EnvironmentObject private var os: OSState
    @State private var items: [KFileItem] = []
    @State private var importing = false
    @State private var preview: URL?
    @State private var renaming: URL?
    @State private var newName = ""
    @State private var styling: URL?
    @State private var working: String?
    @State private var problem: String?
    @State private var search = ""
    @State private var target: URL = KStore.folder("Files")

    private var root: URL { KStore.folder("Files") }

    var body: some View {
        NavigationStack {
            List {
                if search.isEmpty {
                    if let drive = KDriveC.folder {
                        NavigationLink { KDriveCPage(folder: drive, title: "Drive C:") } label: {
                            Label("Drive C: (Casement)", systemImage: "internaldrive")
                        }
                    }
                    OutlineGroup(items, children: \.children) { item in
                        row(item)
                    }
                } else {
                    ForEach(KFileSearch.find(search), id: \.self) { url in
                        row(KFileItem(url: url, isFolder: false, size: 0, modified: Date(), children: nil))
                    }
                }
            }
            .overlay {
                if items.isEmpty && search.isEmpty {
                    ContentUnavailableView {
                        Label("Kestrel Files", systemImage: "folder")
                    } description: {
                        Text("Import files from the Files app, or save photos, songs and notes here.")
                    } actions: {
                        Button("Import Files") { importing = true }.buttonStyle(.glassProminent)
                    }
                }
            }
            .searchable(text: $search)
            .navigationTitle("Files")
            .kPage()
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("New Folder", systemImage: "folder.badge.plus") { newFolder(in: root) }
                    Button("Import", systemImage: "square.and.arrow.down") { target = root; importing = true }
                }
            }
            .refreshable { reload() }
            .onAppear(perform: reload)
            .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                for url in urls {
                    let scoped = url.startAccessingSecurityScopedResource()
                    try? FileManager.default.copyItem(at: url, to: KStore.uniqueURL(in: target, name: url.lastPathComponent))
                    if scoped { url.stopAccessingSecurityScopedResource() }
                }
                reload()
            }
            .quickLookPreview($preview)
            .overlay(alignment: .bottom) {
                if let working {
                    HStack(spacing: 10) { ProgressView(); Text(working) }
                        .padding(.horizontal, 18).padding(.vertical, 12)
                        .glassEffect(.regular, in: .capsule)
                        .padding(.bottom, 20)
                }
            }
            .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            }
            .alert("Rename", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Name", text: $newName)
                Button("Rename") { rename() }
                Button("Cancel", role: .cancel) { renaming = nil }
            }
            .sheet(item: Binding(get: { styling.map { KIdentifiedURL(url: $0) } }, set: { styling = $0?.url })) { item in
                KFolderStyleEditor(url: item.url)
                    .presentationDetents([.medium])
            }
        }
    }

    private func archive(_ title: String, _ work: @escaping () async throws -> URL) {
        guard working == nil else { return }
        working = title
        Task {
            do { _ = try await work() }
            catch { problem = error.localizedDescription }
            working = nil
            reload()
        }
    }

    private func openTerminal(_ folder: URL) {
        let base = root.standardizedFileURL.path
        let path = KLinux.sharePath + folder.standardizedFileURL.path.dropFirst(base.count)
        _ = KTerminals.shared.open(folder.lastPathComponent, folder: path)
        os.open(.terminal)
    }

    private func row(_ item: KFileItem) -> some View {
        HStack(spacing: 12) {
            if item.isFolder {
                ZStack {
                    Image(systemName: "folder.fill").font(.title2).foregroundStyle(KFolderStyle.color(item.url))
                    if let emoji = KFolderStyle.emoji(item.url) {
                        Text(emoji).font(.system(size: 11)).offset(y: 2)
                    }
                }
                .frame(width: 32)
            } else if KFileKind.isImage(item.url), let image = UIImage(contentsOfFile: item.url.path)?.preparingThumbnail(of: CGSize(width: 64, height: 64)) {
                Image(uiImage: image).resizable().scaledToFill().frame(width: 32, height: 32).clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Image(systemName: KFileKind.symbol(for: item.url)).font(.title3).foregroundStyle(Color.accentColor).frame(width: 32)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(item.url.lastPathComponent).lineLimit(1)
                Text(item.isFolder ? "\(item.children?.count ?? 0) items" : "\(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file)) · \(item.modified.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if !item.isFolder {
                if KFileKind.openers(for: item.url).first == .preview || KFileKind.openers(for: item.url).isEmpty {
                    preview = item.url
                } else {
                    KFileKind.open(item.url, os: os)
                }
            }
        }
        .contextMenu {
            if !item.isFolder {
                Button("Quick Look", systemImage: "eye") { preview = item.url }
                Menu("Open With", systemImage: "arrow.up.forward.app") {
                    ForEach(KFileKind.openers(for: item.url)) { app in
                        Button(app.name, systemImage: app.symbol) { KFileKind.open(item.url, with: app, os: os) }
                    }
                    if item.url.pathExtension.lowercased() == "ipa" {
                        Button("Install in Apps", systemImage: "square.and.arrow.down") {
                            KestrelBridge.shared.installIPAs?([item.url])
                            KestrelBridge.shared.openContainer()
                        }
                    }
                }
                ShareLink(item: item.url) { Label("Share", systemImage: "square.and.arrow.up") }
            } else {
                Button("New Folder Inside", systemImage: "folder.badge.plus") { newFolder(in: item.url) }
                Button("Import Here", systemImage: "square.and.arrow.down") { target = item.url; importing = true }
                Button("Color & Emoji", systemImage: "paintpalette") { styling = item.url }
            }
            if KArchives.canOpen(item.url) {
                Button("Uncompress", systemImage: "arrow.up.bin") {
                    archive("Uncompressing…") { try await KArchives.open(item.url) }
                }
            }
            Button("Compress", systemImage: "doc.zipper") {
                archive("Compressing…") { try await KArchives.zip(item.url) }
            }
            if item.isFolder {
                Button("Open in Terminal", systemImage: "terminal") { openTerminal(item.url) }
            }
            Button("Rename", systemImage: "pencil") { newName = item.url.lastPathComponent; renaming = item.url }
            Button("Duplicate", systemImage: "plus.square.on.square") {
                try? FileManager.default.copyItem(at: item.url, to: KStore.uniqueURL(in: item.url.deletingLastPathComponent(), name: item.url.lastPathComponent))
                reload()
            }
            Button("Delete", systemImage: "trash", role: .destructive) {
                try? FileManager.default.removeItem(at: item.url)
                reload()
            }
        }
    }

    private func reload() {
        items = KFileItem.list(root)
    }

    private func newFolder(in folder: URL) {
        let url = KStore.uniqueURL(in: folder, name: "New Folder")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        reload()
        newName = url.lastPathComponent
        renaming = url
    }

    private func rename() {
        guard let url = renaming else { return }
        let clean = newName.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/", with: "-")
        if !clean.isEmpty {
            try? FileManager.default.moveItem(at: url, to: url.deletingLastPathComponent().appendingPathComponent(clean))
        }
        renaming = nil
        reload()
    }
}

@available(iOS 26.0, *)
struct KIdentifiedURL: Identifiable {
    let url: URL
    var id: URL { url }
}

@available(iOS 26.0, *)
private struct KFolderStyleEditor: View {
    let url: URL
    @State private var color = 0
    @State private var emoji = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Color") {
                    HStack {
                        ForEach(KFolderStyle.colors.indices, id: \.self) { i in
                            Image(systemName: "folder.fill")
                                .font(.title2)
                                .foregroundStyle(KFolderStyle.colors[i])
                                .padding(4)
                                .background(Circle().stroke(Color.accentColor, lineWidth: color == i ? 2 : 0))
                                .onTapGesture { color = i }
                        }
                    }
                }
                Section("Emoji") {
                    TextField("One emoji, like 📚", text: $emoji)
                }
            }
            .navigationTitle(url.lastPathComponent)
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                color = UserDefaults.standard.integer(forKey: KFolderStyle.key(url) + ".color")
                emoji = KFolderStyle.emoji(url) ?? ""
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        UserDefaults.standard.set(color, forKey: KFolderStyle.key(url) + ".color")
                        UserDefaults.standard.set(String(emoji.prefix(2)), forKey: KFolderStyle.key(url) + ".emoji")
                        dismiss()
                    }
                }
            }
        }
    }
}
