// Modified for Kestrel OS V2.1 on 2026-12-31.
// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import Foundation

enum KV2Rules {
    static let host = "com.kestrelos.app"

    static func validBundleID(_ text: String) -> Bool {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        return (3...255).contains(text.utf8.count) && parts.count >= 2 && parts.allSatisfy { part in
            !part.isEmpty && part.first != "-" && part.last != "-" && part.utf8.allSatisfy { c in
                (65...90).contains(c) || (97...122).contains(c) || (48...57).contains(c) || c == 45
            }
        }
    }

    static func isHost(_ bundleID: String, signedID: String?) -> Bool {
        let id = bundleID.lowercased()
        return id == host || id == signedID?.lowercased() || id == "app.reiko.zcontainer" ||
            id.hasPrefix("app.reiko.zcontainer.")
    }

    static func validName(_ value: String) -> Bool {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return !text.isEmpty && text.count <= 42 &&
            text.rangeOfCharacter(from: .controlCharacters) == nil &&
            text.rangeOfCharacter(from: CharacterSet(charactersIn: "/\\:")) == nil
    }

    /// Match the app that is actually running. A row in SideStore's database
    /// isn't evidence that the device replaced its installed provisioning profile.
    static func renewed(previous: Date, current: Date?, previousTeam: String, currentTeam: String,
                        previousID: String, currentID: String) -> Bool {
        guard let current, current > previous, !previousTeam.isEmpty, previousTeam == currentTeam,
              !previousID.isEmpty, previousID == currentID else { return false }
        return true
    }

    static func matchesBuild(_ info: [String: Any], build: String, edition: String) -> Bool {
        !build.isEmpty && !edition.isEmpty && (info["CFBundleIdentifier"] as? String) == host &&
        (info["CFBundleExecutable"] as? String) == "LiveContainer" &&
        (info["KestrelRevision"] as? String) == build &&
        (info["KestrelEdition"] as? String) == edition
    }

    static func pairingType(_ dictionary: [String: Any]) -> String? {
        func present(_ key: String) -> Bool {
            if let data = dictionary[key] as? Data { return !data.isEmpty }
            if let text = dictionary[key] as? String { return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            return false
        }
        if ["private_key", "public_key", "identifier"].allSatisfy(present) { return "remote" }
        if ["HostID", "HostPrivateKey", "DeviceCertificate"].allSatisfy(present) { return "lockdown" }
        return nil
    }
}

enum KRepositoryURL {
    static func resolve(_ raw: String?, from base: URL? = nil) -> URL? {
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty, value.utf8.count <= 8192, !value.contains("\\"),
              let url = URL(string: value, relativeTo: base)?.absoluteURL,
              url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    static func source(_ value: String) -> URL? {
        var raw = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if !raw.contains("://") { raw = "https://" + raw }
        guard var parts = URLComponents(string: raw) else { return nil }
        if ["altstore", "sidestore"].contains(parts.scheme?.lowercased() ?? "") {
            guard parts.host?.lowercased() == "source",
                  let wrapped = parts.queryItems?.first(where: { $0.name == "url" })?.value,
                  let inner = URLComponents(string: wrapped) else { return nil }
            parts = inner
        }
        parts.fragment = nil
        parts.host = parts.host?.lowercased()
        parts.scheme = parts.scheme?.lowercased()
        if parts.path == "/" { parts.path = "" }
        return resolve(parts.string)
    }
}

struct KSourceFile {
    struct App: Identifiable, Hashable {
        struct Version: Hashable {
            let version: String?
            let downloadURL: URL
            let size: Int?
            let localizedDescription: String?
            let sha256: String?
        }
        let name: String
        let bundleIdentifier: String?
        let developerName: String?
        let subtitle: String?
        let localizedDescription: String?
        let iconURL: String?
        let tintColor: String?
        let sourceName: String
        let repository: String
        let versions: [Version]
        var index = 0
        var chosen: Version { versions[index] }
        var id: String { repository + "|" + (bundleIdentifier ?? name) }
        var latestURL: URL? { chosen.downloadURL }
        var latestVersion: String? { chosen.version }
        var latestSize: Int? { chosen.size }
        func matches(_ search: String) -> Bool {
            search.isEmpty || [name, developerName, bundleIdentifier, subtitle, sourceName]
                .compactMap { $0 }.contains { $0.localizedCaseInsensitiveContains(search) }
        }
    }
    let name: String
    let apps: [App]
    let skipped: Int

    init(data: Data, base: URL) throws {
        typealias Object = [String: Any]
        guard data.count <= 16 * 1024 * 1024, let root = try JSONSerialization.jsonObject(with: data) as? Object,
              let entries = root["apps"] as? [Any], entries.count <= 20000 else { throw CocoaError(.fileReadCorruptFile) }
        func text(_ obj: Object, _ key: String) -> String? {
            let s = (obj[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return s?.isEmpty == false ? s : nil
        }
        let title = text(root, "name") ?? base.host ?? "App source"
        name = title
        var result: [App] = []
        var seen = Set<String>()
        for case let item as Object in entries {
            guard let displayName = text(item, "name") else { continue }
            let id = text(item, "bundleIdentifier")
            let key = (id ?? displayName).lowercased()
            guard !seen.contains(key) else { continue }
            let versions = (item["versions"] as? [Any] ?? []).compactMap { $0 as? Object }
            let records = versions.isEmpty ? [item] : versions
            let builds: [App.Version] = records.compactMap { version in
                guard let url = KRepositoryURL.resolve(text(version, "downloadURL"), from: base) else { return nil }
                let size = (version["size"] as? Int) ?? text(version,"size").flatMap(Int.init)
                let sameFile = text(item, "downloadURL").flatMap { KRepositoryURL.resolve($0, from: base) } == url
                let rawHash = version["sha256"] ?? (sameFile ? item["sha256"] : nil)
                let checksum = (rawHash as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                if rawHash != nil {
                    guard let checksum, checksum.utf8.count == 64, checksum.allSatisfy({ $0.isHexDigit }) else { return nil }
                }
                return .init(version: text(version, "version"), downloadURL: url, size: size,
                             localizedDescription: text(version, "localizedDescription"), sha256: checksum?.lowercased())
            }
            guard !builds.isEmpty else { continue }
            seen.insert(key)
            result.append(App(name: displayName, bundleIdentifier: id, developerName: text(item, "developerName"),
                              subtitle: text(item, "subtitle"), localizedDescription: text(item, "localizedDescription"),
                              iconURL: KRepositoryURL.resolve(text(item, "iconURL"), from: base)?.absoluteString,
                              tintColor: text(item, "tintColor"), sourceName: title, repository: base.absoluteString, versions: builds))
        }
        apps = result
        skipped = entries.count - result.count
    }
}
