// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import Foundation

struct KWebPin: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var address: String
    var symbol: String
    var ink: String

    var homeID: String { "web-" + id.uuidString.lowercased() }

    /// Accept a bare domain or an HTTPS address. Never turn invalid input into a search.
    static func normalize(_ value: String) -> String? {
        var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 4096, !text.contains("\\"),
              !text.contains(where: { $0.isWhitespace || $0.isNewline }) else { return nil }
        if !text.lowercased().hasPrefix("https://") {
            if text.contains("://") || text.hasPrefix("/") { return nil }
            text = "https://" + text
        }
        guard var parts = URLComponents(string: text),
              parts.scheme?.lowercased() == "https",
              parts.user == nil, parts.password == nil,
              let host = parts.host, host.contains("."), !host.hasPrefix("."), !host.hasSuffix("."),
              host.utf8.count <= 253,
              host.split(separator: ".", omittingEmptySubsequences: false).allSatisfy({ label in
                  !label.isEmpty && label.count <= 63 && !label.hasPrefix("-") && !label.hasSuffix("-") &&
                  label.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
              }),
              parts.port.map({ (1...65535).contains($0) }) ?? true else { return nil }
        parts.scheme = "https"
        return parts.url?.absoluteString
    }

    static let key = "kestrel.webPins.v2"
    static let changed = Notification.Name("KestrelWebPinsDidChange")
    static let limit = 100

    static func all(in store: UserDefaults = .standard) -> [Self] {
        guard let bytes = store.data(forKey: key),
              let decoded = try? JSONDecoder().decode([Self].self, from: bytes) else { return [] }
        var seen = Set<UUID>()
        return decoded.prefix(limit).filter { pin in
            !pin.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            pin.title.count <= 32 && normalize(pin.address) != nil && seen.insert(pin.id).inserted
        }
    }

    static func get(_ id: String) -> Self? {
        guard id.hasPrefix("web-") else { return nil }
        return all().first(where: { $0.homeID == id })
    }
}
