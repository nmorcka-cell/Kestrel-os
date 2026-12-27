import QuickLook
import SwiftUI

/// Casement's drive C: inside Kestrel Files: the same files Windows programs
/// see. Folders load one at a time, because drive C: holds thousands of files.
@available(iOS 26.0, *)
@MainActor
enum KDriveC {
    /// The folder that is drive C:, once Casement has been opened.
    static var folder: URL? {
        guard let app = KWindowsSetup.shared.app else { return nil }
        for container in app.appInfo.containers {
            let drive = container.containerURL.appendingPathComponent("Documents/wine/drive_c", isDirectory: true)
            if FileManager.default.fileExists(atPath: drive.path) { return drive }
        }
        return nil
    }
}

@available(iOS 26.0, *)
struct KDriveCPage: View {
    let folder: URL
    let title: String
    @State private var items: [URL] = []
    @State private var preview: URL?
    @State private var importing = false
    @State private var naming = false
    @State private var newName = ""
    @State private var deleting: URL?
    @State private var problem: String?

    var body: some View {
        List {
            ForEach(items, id: \.self) { url in
                if url.hasDirectoryPath {
                    NavigationLink { KDriveCPage(folder: url, title: url.lastPathComponent) } label: { label(url, "folder.fill") }
                        .contextMenu { menu(url) }
                } else {
                    Button { preview = url } label: { label(url, KFileKind.symbol(for: url)) }
                        .contextMenu { menu(url) }
                }
            }
        }
        .overlay { if items.isEmpty { ContentUnavailableView("Empty Folder", systemImage: "folder") } }
        .navigationTitle(title)
        .kPage()
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("New Folder", systemImage: "folder.badge.plus") { newName = ""; naming = true }
                Button("Import", systemImage: "square.and.arrow.down") { importing = true }
            }
        }
        .onAppear(perform: load)
        .refreshable { load() }
        .quickLookPreview($preview)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item, .folder], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                do { try FileManager.default.copyItem(at: url, to: KStore.uniqueURL(in: folder, name: url.lastPathComponent)) }
                catch { problem = error.localizedDescription }
                if scoped { url.stopAccessingSecurityScopedResource() }
            }
            load()
        }
        .alert("New Folder", isPresented: $naming) {
            TextField("Name", text: $newName)
            Button("Make") { make() }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete \(deleting?.lastPathComponent ?? "")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let deleting { do { try FileManager.default.removeItem(at: deleting) } catch { problem = error.localizedDescription } }
                deleting = nil
                load()
            }
        } message: { Text("Windows programs that need it may stop working.") }
        .alert("Couldn't Do That", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(problem ?? "") }
    }

    private func label(_ url: URL, _ symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(url.lastPathComponent).foregroundStyle(.primary).lineLimit(1)
                if !url.hasDirectoryPath, let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                    Text(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)).font(.caption).foregroundStyle(.secondary)
                }
            }
        } icon: { Image(systemName: symbol).foregroundStyle(.tint) }
    }

    @ViewBuilder private func menu(_ url: URL) -> some View {
        if !url.hasDirectoryPath {
            ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
        }
        Button("Copy to Kestrel Files", systemImage: "doc.on.doc") {
            do { try FileManager.default.copyItem(at: url, to: KStore.uniqueURL(in: KStore.folder("Files"), name: url.lastPathComponent)) }
            catch { problem = error.localizedDescription }
        }
        Button("Delete", systemImage: "trash", role: .destructive) { deleting = url }
    }

    private func load() {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey], options: [.skipsHiddenFiles])) ?? []
        items = all.sorted {
            if $0.hasDirectoryPath != $1.hasDirectoryPath { return $0.hasDirectoryPath }
            return $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
    }

    private func make() {
        let clean = newName.components(separatedBy: CharacterSet(charactersIn: "\\/:*?\"<>|")).joined().trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return }
        do { try FileManager.default.createDirectory(at: folder.appendingPathComponent(clean, isDirectory: true), withIntermediateDirectories: false) }
        catch { problem = error.localizedDescription }
        load()
    }
}
