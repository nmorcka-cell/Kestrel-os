// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI

/// An .ipa kept in Kestrel Sign.
struct KIPA: Codable, Identifiable, Equatable {
    var id = UUID()
    var file: String
    var name: String
    var bundleID: String
    var version: String
    var build: String
    var minimumOS: String?
    var size: Int64
    var added = Date.now
    /// Nil when the check couldn't tell.
    var isEncrypted: Bool?
    var isEditedCopy: Bool? = nil

    @available(iOS 26.0, *)
    var url: URL { KIPALibrary.folder.appending(path: file) }
    @available(iOS 26.0, *)
    var iconURL: URL { KIPALibrary.icons.appending(path: id.uuidString + ".png") }
}

/// How an .ipa compares with what is installed.
enum KIPAStatus: Equatable {
    case encrypted, notInstalled, installed, update(from: String), older(than: String)

    var label: String {
        switch self {
        case .encrypted: "Encrypted, can't be signed"
        case .notInstalled: "Not installed"
        case .installed: "Installed"
        case .update(let version): "Update from \(version)"
        case .older(let version): "Older than installed \(version)"
        }
    }

    var color: Color {
        switch self {
        case .encrypted: .red
        case .notInstalled: .secondary
        case .installed: .green
        case .update: .blue
        case .older: .orange
        }
    }
}

/// The .ipa files imported into Kestrel Sign.
@available(iOS 26.0, *)
@MainActor
final class KIPALibrary: ObservableObject {
    static let shared = KIPALibrary()

    @Published private(set) var items: [KIPA]
    @Published private(set) var importing = 0

    nonisolated static var folder: URL { KStore.folder("IPAs") }
    nonisolated static var icons: URL { KStore.folder("Sign/Icons") }

    private init() {
        let saved = KStore.load([KIPA].self, from: "sign-ipas.json") ?? []
        items = saved.filter { FileManager.default.fileExists(atPath: Self.folder.appending(path: $0.file).path) }
    }

    /// Copies .ipa files in and reads them. Returns what went wrong, by file.
    func add(_ urls: [URL], keepingOriginal: Bool = false) async -> [String] {
        var problems: [String] = []
        importing = urls.count
        for url in urls {
            do {
                var item = try await Task.detached(priority: .userInitiated) { try Self.bringIn(url) }.value
                // The same version again replaces the copy that was here.
                item.isEditedCopy = keepingOriginal
                if !keepingOriginal {
                    let matching = items.filter { $0.isEditedCopy != true && $0.bundleID == item.bundleID && $0.version == item.version && $0.build == item.build }
                    for old in matching { remove(old) }
                }
                withAnimation(.snappy) { items.insert(item, at: 0) }
                save()
                if item.isEncrypted == true { problems.append(KSignError.encrypted(item.name).localizedDescription) }
            } catch {
                problems.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
            importing -= 1
        }
        importing = 0
        return problems
    }

    func remove(_ item: KIPA) {
        try? FileManager.default.removeItem(at: item.url)
        try? FileManager.default.removeItem(at: item.iconURL)
        withAnimation(.snappy) { items.removeAll { $0.id == item.id } }
        save()
    }

    func status(of item: KIPA, among apps: [LCAppModel]) -> KIPAStatus {
        if item.isEncrypted == true { return .encrypted }
        guard let app = apps.first(where: { $0.bundleIdentifier == item.bundleID }) else { return .notInstalled }
        switch item.version.compare(app.version, options: .numeric) {
        case .orderedSame: return .installed
        case .orderedDescending: return .update(from: app.version)
        case .orderedAscending: return .older(than: app.version)
        }
    }

    private func save() { KStore.save(items, to: "sign-ipas.json") }

    // MARK: Reading a file, off the main thread

    private nonisolated static func bringIn(_ source: URL) throws -> KIPA {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        let id = UUID()
        let file = id.uuidString + ".ipa"
        let target = folder.appending(path: file)
        try fm.copyItem(at: source, to: target)
        do {
            return try read(target, id: id, file: file)
        } catch {
            try? fm.removeItem(at: target)
            throw error
        }
    }

    private nonisolated static func read(_ url: URL, id: UUID, file: String) throws -> KIPA {
        let fm = FileManager.default
        let peek = fm.temporaryDirectory.appending(path: "Sign-" + UUID().uuidString, directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: peek) }
        guard let bundle = ipaPeekBundle(url.path, peek.path),
              let info = NSDictionary(contentsOfFile: bundle + "/Info.plist") as? [String: Any],
              let bundleID = info["CFBundleIdentifier"] as? String else { throw KSignError.notIPA }
        let app = LCAppInfo(bundlePath: bundle)
        if let icon = app?.iconIsDarkIcon(false) ?? app?.iconIsDarkIcon(true), let png = icon.pngData() {
            try? png.write(to: icons.appending(path: id.uuidString + ".png"))
        }
        var encrypted: Bool?
        if let executable = info["CFBundleExecutable"] as? String {
            encrypted = PerchArchive.encryptionState(ofExecutable: executable, inIPA: url.path)?.boolValue
        }
        let version = info["CFBundleShortVersionString"] as? String
        let build = info["CFBundleVersion"] as? String
        return KIPA(id: id, file: file,
                    name: info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? bundleID,
                    bundleID: bundleID, version: version ?? build ?? "1.0", build: build ?? "",
                    minimumOS: info["MinimumOSVersion"] as? String,
                    size: (try? fm.attributesOfItem(atPath: url.path))?[.size] as? Int64 ?? 0,
                    isEncrypted: encrypted)
    }
}
