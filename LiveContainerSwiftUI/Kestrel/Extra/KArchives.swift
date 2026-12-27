//
//  KArchives.swift
//  Kestrel OS
//
//  Making and opening archives in Kestrel Files.
//
import Foundation

@available(iOS 26.0, *)
enum KArchives {
    /// Endings that `open` can take.
    private static let endings = ["zip", "tar", "gz", "tgz", "bz2", "tbz", "xz", "txz", "7z", "cpio", "ipa", "deb"]

    static func canOpen(_ url: URL) -> Bool { endings.contains(url.pathExtension.lowercased()) }

    /// Zips a file or folder beside itself.
    static func zip(_ url: URL) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            var problem: NSError?
            var result: Result<URL, Error>?
            // The system makes the zip itself when a folder is read "for uploading".
            // A single file goes in a folder first, since only folders get zipped.
            let fm = FileManager.default
            let work = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            defer { try? fm.removeItem(at: work) }
            var source = url
            if (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory != true {
                source = work.appendingPathComponent(url.deletingPathExtension().lastPathComponent, isDirectory: true)
                try fm.createDirectory(at: source, withIntermediateDirectories: true)
                try fm.copyItem(at: url, to: source.appendingPathComponent(url.lastPathComponent))
            }
            NSFileCoordinator().coordinate(readingItemAt: source, options: .forUploading, error: &problem) { zipped in
                result = Result {
                    let name = url.deletingPathExtension().lastPathComponent + ".zip"
                    let target = KStore.uniqueURL(in: url.deletingLastPathComponent(), name: name)
                    try fm.copyItem(at: zipped, to: target)
                    return target
                }
            }
            if let problem { throw problem }
            guard let result else { throw CocoaError(.fileWriteUnknown) }
            return try result.get()
        }.value
    }

    /// Opens an archive into a new folder beside it.
    static func open(_ url: URL) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            var name = url.deletingPathExtension().lastPathComponent
            if name.lowercased().hasSuffix(".tar") { name.removeLast(4) }
            let target = KStore.uniqueURL(in: url.deletingLastPathComponent(), name: name.isEmpty ? "Archive" : name)
            try fm.createDirectory(at: target, withIntermediateDirectories: true)
            guard extract(url.path, target.path, Progress()) == 0 else {
                try? fm.removeItem(at: target)
                throw KArchiveError()
            }
            return target
        }.value
    }
}

struct KArchiveError: LocalizedError {
    var errorDescription: String? { "This archive couldn't be opened. It may be damaged, or need a password." }
}
