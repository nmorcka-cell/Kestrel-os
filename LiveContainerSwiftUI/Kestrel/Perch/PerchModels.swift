//
//  PerchModels.swift
//  Kestrel OS — Perch tweak store
//
//  Repos, packages and installs, plus the small parsers Perch needs for
//  APT's text formats (Release, Packages and control files).
//

import Foundation

/// An APT repo the user added.
struct PerchRepo: Codable, Identifiable, Hashable {
    /// The repo's base address, always ending in "/".
    var url: String
    var name: String?
    var details: String?
    var lastRefreshed: Date?
    var packageCount: Int = 0
    var lastError: String?

    var id: String { url }

    var displayName: String {
        if let name, !name.isEmpty { return name }
        return URL(string: url)?.host ?? url
    }

    var iconURL: URL? { URL(string: url + "CydiaIcon.png") }

    /// Turns what the user typed into a repo base address.
    static func normalize(_ typed: String) -> String? {
        var text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(" ") else { return nil }
        if !text.lowercased().hasPrefix("http://") && !text.lowercased().hasPrefix("https://") {
            text = "https://" + text
        }
        guard let url = URL(string: text), let host = url.host, host.contains(".") else { return nil }
        if !text.hasSuffix("/") { text += "/" }
        return text
    }
}

/// One package in a repo's index.
struct PerchPackage: Codable, Identifiable, Hashable {
    let identifier: String
    let name: String
    let version: String
    let summary: String
    let details: String
    let author: String?
    let maintainer: String?
    let section: String?
    let depends: String?
    let architecture: String?
    let filename: String
    let size: Int64?
    let icon: String?
    let depiction: String?
    let tags: String?
    let repoURL: String
    /// Where Filename is resolved from.
    let downloadBase: String

    var id: String { repoURL + "|" + identifier }

    /// Bought packages need an account with the seller, which Perch doesn't do.
    var isPaid: Bool {
        (tags ?? "").lowercased().contains("cydia::commercial")
    }

    var isRootless: Bool { architecture == "iphoneos-arm64" || architecture == "iphoneos-arm64e" }

    var iconURL: URL? {
        guard let icon, let url = URL(string: icon),
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else { return nil }
        return url
    }

    var depictionURL: URL? {
        guard let depiction, let url = URL(string: depiction), url.scheme?.lowercased() == "https" else { return nil }
        return url
    }

    var downloadURL: URL? {
        var path = filename
        while path.hasPrefix("./") { path.removeFirst(2) }
        if let absolute = URL(string: path), let scheme = absolute.scheme?.lowercased(),
           scheme == "https" || scheme == "http" {
            return absolute
        }
        while path.hasPrefix("/") { path.removeFirst() }
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        return URL(string: downloadBase + encoded)
    }

    var sizeText: String? {
        guard let size, size > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    /// Words that hint a package changes SpringBoard or the system, shown as a warning before download.
    var looksSystemWide: Bool {
        let s = (section ?? "").lowercased()
        return s.contains("theme") || s.contains("springboard") || s.contains("system")
            || s.contains("lock") || s.contains("control center") || s.contains("widget")
    }

    init?(stanza: [String: String], repoURL: String, downloadBase: String) {
        guard let identifier = stanza["package"], !identifier.isEmpty,
              let version = stanza["version"], !version.isEmpty,
              let filename = stanza["filename"], !filename.isEmpty else { return nil }
        self.identifier = identifier
        self.version = version
        self.filename = filename
        self.name = stanza["name"].flatMap { $0.isEmpty ? nil : $0 } ?? identifier
        let description = stanza["description"] ?? ""
        let lines = description.components(separatedBy: "\n")
        self.summary = lines.first?.trimmingCharacters(in: .whitespaces) ?? ""
        self.details = lines.dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        self.author = PerchPackage.cleanPerson(stanza["author"])
        self.maintainer = PerchPackage.cleanPerson(stanza["maintainer"])
        self.section = stanza["section"]
        self.depends = stanza["depends"] ?? stanza["pre-depends"]
        self.architecture = stanza["architecture"]
        self.size = stanza["size"].flatMap { Int64($0) }
        self.icon = stanza["icon"]
        self.depiction = stanza["depiction"]
        self.tags = stanza["tag"]
        self.repoURL = repoURL
        self.downloadBase = downloadBase
    }

    /// "Jane Doe <jane@example.com>" becomes "Jane Doe".
    private static func cleanPerson(_ value: String?) -> String? {
        guard var value, !value.isEmpty else { return nil }
        if let open = value.firstIndex(of: "<") {
            value = String(value[..<open])
        }
        value = value.trimmingCharacters(in: .whitespaces)
        return value.isEmpty ? nil : value
    }
}

/// Where a tweak is installed.
enum PerchTarget: Codable, Hashable {
    /// Every app run inside Kestrel (the root of the Tweaks folder).
    case allApps
    /// One app: its bundle ID, name, and the tweak folder it uses.
    case app(bundleID: String, name: String, folder: String)

    var key: String {
        switch self {
        case .allApps: return "all"
        case .app(let bundleID, _, _): return "app:" + bundleID
        }
    }

    var label: String {
        switch self {
        case .allApps: return "All apps"
        case .app(_, let name, _): return name
        }
    }
}

/// A package Perch installed for one target.
struct PerchInstall: Codable, Identifiable, Hashable {
    let packageID: String
    let name: String
    let version: String
    let repoURL: String
    let iconURL: String?
    let target: PerchTarget
    /// Paths relative to the Tweaks folder that belong to this install.
    let items: [String]
    let installedAt: Date
    let notes: [String]

    var id: String { packageID + "@" + target.key }
}

/// Reads Debian's "Key: value" format, as used by Release, Packages and control files.
enum ControlParser {
    static func stanzas(_ text: String) -> [[String: String]] {
        var result: [[String: String]] = []
        var current: [String: String] = [:]
        var lastKey: String?
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = Substring(rawLine)
            if line.hasSuffix("\r") { line = line.dropLast() }
            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                if !current.isEmpty { result.append(current) }
                current = [:]
                lastKey = nil
                continue
            }
            if line.first == " " || line.first == "\t" {
                guard let key = lastKey else { continue }
                var more = line.trimmingCharacters(in: .whitespaces)
                if more == "." { more = "" }
                current[key, default: ""] += "\n" + more
                continue
            }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            current[key] = value
            lastKey = key
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    static func first(_ text: String) -> [String: String] {
        stanzas(text).first ?? [:]
    }
}

/// Debian version comparison, as dpkg does it.
enum DebVersion {
    /// Negative when a < b, zero when equal, positive when a > b.
    static func compare(_ a: String, _ b: String) -> Int {
        let (ea, ua, ra) = split(a)
        let (eb, ub, rb) = split(b)
        if ea != eb { return ea < eb ? -1 : 1 }
        let u = verrevcmp(ua, ub)
        if u != 0 { return u }
        return verrevcmp(ra, rb)
    }

    private static func split(_ v: String) -> (Int, String, String) {
        var rest = Substring(v)
        var epoch = 0
        if let colon = rest.firstIndex(of: ":"), let e = Int(rest[..<colon]) {
            epoch = e
            rest = rest[rest.index(after: colon)...]
        }
        if let dash = rest.lastIndex(of: "-") {
            return (epoch, String(rest[..<dash]), String(rest[rest.index(after: dash)...]))
        }
        return (epoch, String(rest), "")
    }

    private static func isDigit(_ c: UInt8) -> Bool { c >= 48 && c <= 57 }
    private static func isLetter(_ c: UInt8) -> Bool { (c >= 65 && c <= 90) || (c >= 97 && c <= 122) }

    private static func order(_ c: UInt8?) -> Int {
        guard let c else { return 0 }
        if isDigit(c) { return 0 }
        if isLetter(c) { return Int(c) }
        if c == UInt8(ascii: "~") { return -1 }
        return Int(c) + 256
    }

    private static func verrevcmp(_ a: String, _ b: String) -> Int {
        let x = Array(a.utf8), y = Array(b.utf8)
        var i = 0, j = 0
        while i < x.count || j < y.count {
            var firstDiff = 0
            while (i < x.count && !isDigit(x[i])) || (j < y.count && !isDigit(y[j])) {
                let ac = order(i < x.count ? x[i] : nil)
                let bc = order(j < y.count ? y[j] : nil)
                if ac != bc { return ac - bc }
                i += 1
                j += 1
            }
            while i < x.count && x[i] == UInt8(ascii: "0") { i += 1 }
            while j < y.count && y[j] == UInt8(ascii: "0") { j += 1 }
            while i < x.count && isDigit(x[i]) && j < y.count && isDigit(y[j]) {
                if firstDiff == 0 { firstDiff = Int(x[i]) - Int(y[j]) }
                i += 1
                j += 1
            }
            if i < x.count && isDigit(x[i]) { return 1 }
            if j < y.count && isDigit(y[j]) { return -1 }
            if firstDiff != 0 { return firstDiff }
        }
        return 0
    }
}
