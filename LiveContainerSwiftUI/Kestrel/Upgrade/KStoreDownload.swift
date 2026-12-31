// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import CryptoKit

enum KStoreDownload {
    struct Problem: LocalizedError {
        let detail: String
        var errorDescription: String? { detail }
        init(_ value: String) { detail = value }
    }

    /// A checksum authenticates the bytes relative to a feed. The feed's
    /// publisher still has to be trusted by the person who added it.
    static func digest(_ url: URL) throws -> String {
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        var hash = SHA256()
        while let bytes = try input.read(upToCount: 1024 * 1024), !bytes.isEmpty {
            try Task.checkCancellation()
            hash.update(data: bytes)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func verified(_ url: URL, for app: KSourceFile.App) throws -> URL {
        if let expected = app.chosen.sha256 {
            guard expected.count == 64, expected.allSatisfy({ $0.isHexDigit }),
                  try digest(url) == expected else {
                throw Problem("This file doesn't match the SHA-256 value in the source. Installation stopped.")
            }
        }
        let fm = FileManager.default
        let peek = fm.temporaryDirectory.appendingPathComponent("StoreRead-" + UUID().uuidString)
        defer { try? fm.removeItem(at: peek) }
        guard let root = ipaPeekBundle(url.path, peek.path),
              let info = NSDictionary(contentsOfFile: root + "/Info.plist") as? [String: Any],
              let actual = info["CFBundleIdentifier"] as? String,
              let executable = info["CFBundleExecutable"] as? String,
              !executable.isEmpty, !executable.contains("/"), executable != ".." else {
            throw Problem("The downloaded file doesn't contain an iOS app.")
        }
        if let expected = app.bundleIdentifier, actual.caseInsensitiveCompare(expected) != .orderedSame {
            throw Problem("The source lists \(expected), but the file contains \(actual). Nothing was installed.")
        }
        guard !KV2Rules.isHost(actual, signedID: Bundle.main.bundleIdentifier) else {
            throw Problem("Use Kestrel Sign to refresh Kestrel itself.")
        }
        if PerchArchive.encryptionState(ofExecutable: executable, inIPA: url.path)?.boolValue == true {
            throw Problem("This app is encrypted and can't be installed in Kestrel.")
        }
        let destination = fm.temporaryDirectory.appendingPathComponent("KestrelStore", isDirectory: true)
        try fm.createDirectory(at: destination, withIntermediateDirectories: true)
        let target = destination.appendingPathComponent(UUID().uuidString + ".ipa")
        try fm.moveItem(at: url, to: target)
        return target
    }
}
