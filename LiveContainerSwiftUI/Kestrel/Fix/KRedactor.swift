import Foundation

/// Takes private things out of text before it can be copied or shared.
/// It would rather take out too much than too little.
struct KRedactor {
    /// Names to take out wherever they appear, like the person's own.
    private let names: [String]
    private var teams: [String: String] = [:]

    init(names: [String] = []) {
        // Short words would take pieces out of other words.
        self.names = Array(Set(names.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { $0.count >= 3 }))
            .sorted { $0.count > $1.count }
    }

    private static func regex(_ pattern: String, _ options: NSRegularExpression.Options = [.caseInsensitive]) -> NSRegularExpression {
        // The patterns are fixed and the tests run every one of them.
        try! NSRegularExpression(pattern: pattern, options: options)
    }

    private static let keyBlock = regex("-----BEGIN [A-Z ]+-----.*?(-----END [A-Z ]+-----|$)", [.dotMatchesLineSeparators])
    private static let dataBlock = regex("<(data|key)>\\s*[A-Za-z0-9+/=\\s]{24,}\\s*</\\1>", [])
    private static let email = regex("[A-Z0-9._%+-]+(@|%40)[A-Z0-9.-]+\\.[A-Z]{2,}")
    private static let githubToken = regex("\\b(gh[pousr]_[A-Za-z0-9]{10,}|github_pat_[A-Za-z0-9_]{10,})")
    private static let bearer = regex("\\b(bearer|basic)\\s+[A-Z0-9._~+/=-]{8,}")
    private static let secret = regex("([\"']?\\b[A-Z0-9_.-]*(?:password|passwd|passcode|passphrase|secret|token|cookie|session[ _-]?id|api[ _-]?key|private[ _-]?key|public[ _-]?key|adi[ _-]?pb|adsid|dsid|dsprsid|escrow\\w*|host[ _-]?id|system[ _-]?buid|x-apple-[A-Z0-9-]+|x-mme-[A-Z0-9-]+)[\"']?\\s*(?:=>|[:=])\\s*)(\"[^\"\\n]*\"|'[^'\\n]*'|<[^>\\n]*>|[^\\s,;}\\]]+)")
    private static let signInCode = regex("\\b((?:verification|security|two-factor|2fa|sign-in|login|trusted device|sms)[^\\n]{0,24}?\\bcode\\b[^\\n0-9]{0,16})\\d{3}[ -]?\\d{3}\\b")
    private static let deviceNumber = regex("\\b(udid|ecid|imei|meid|serial(?: ?number)?|unique ?(?:device ?|chip ?)?id)(\\s*(?:is|[:=])?\\s*)[\"']?(?=[A-Z-]*[0-9])[0-9A-Z-]{8,}[\"']?")
    private static let udid = regex("\\b([0-9A-F]{8}-[0-9A-F]{16}|[0-9A-F]{40})\\b")
    private static let uuid = regex("\\b[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}\\b")
    private static let certificateName = regex("\\b((?:Apple|iPhone|iOS|Mac)\\s+(?:Development|Developer|Distribution)):\\s*[^()\\n\"',;]+(\\([A-Z0-9]+\\))?")
    private static let webAddress = regex("\\b([a-z][a-z0-9+.-]*)://([^\\s\"'<>“”‘’)\\]]+)")
    private static let path = regex("(?:file://)?(?:/private)?/var/(?:mobile|containers|root|tmp)/(?:(?! /)[^\\n\"'“”‘’<>|:;,()\\[\\]])*", [])
    private static let quotedFile = regex("([“\"'‘])([^“”\"'‘’\\n/]{1,120}\\.([A-Za-z0-9]{1,8}))([”\"'’])", [])
    private static let mac = regex("\\b(?:[0-9A-F]{2}:){5}[0-9A-F]{2}\\b")
    private static let ipv6 = regex("(?<![:\\w])(?:[0-9A-F]{1,4}:){3,7}(?::?[0-9A-F]{1,4})+\\b|\\bfe80::[0-9A-F:%a-z]+")
    private static let ipv4 = regex("(?<![\\d.])(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})(?![\\d.])", [])
    private static let phone = regex("(?<![\\w+])\\+\\d[\\d\\s().-]{7,}\\d", [])
    private static let team = regex("(?<![A-Za-z0-9])(?=[A-Z]*[0-9])(?=[0-9]*[A-Z])[A-Z0-9]{10}(?![A-Za-z0-9])", [])
    private static let namedTeam = regex("(?i:\\bteam)[^A-Za-z0-9\\n]{1,3}(?:(?i:id)[^A-Za-z0-9\\n]{1,3})?[A-Z0-9]{10}(?![A-Za-z0-9])", [])
    private static let longCode = regex("(?<![A-Za-z0-9+/_$-])[A-Za-z0-9+/_-]{32,}={0,2}", [])

    /// Files whose names say what went wrong. Other files' names are the person's own.
    private static let telling: Set<String> = ["ipa", "dylib", "framework", "app", "deb", "appex", "tipa", "exe", "msi", "dll", "swift", "m", "plist", "xz", "gz", "bz2", "zst", "json"]

    mutating func clean(_ text: String) -> String {
        var result = text
        func swap(_ regex: NSRegularExpression, _ template: String) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: template)
        }
        swap(Self.keyBlock, "[key removed]")
        swap(Self.dataBlock, "[data removed]")
        swap(Self.secret, "$1[removed]")
        swap(Self.bearer, "$1 [removed]")
        swap(Self.githubToken, "[token]")
        swap(Self.signInCode, "$1[code]")
        swap(Self.certificateName, "$1: [name]")
        result = Self.replace(Self.webAddress, in: result) { Self.shorten(address: $0) }
        swap(Self.email, "[email]")
        result = Self.replace(Self.path, in: result) { Self.shorten(path: $0) }
        result = Self.replace(Self.quotedFile, in: result) { Self.shorten(quoted: $0) }
        swap(Self.deviceNumber, "$1$2[device]")
        swap(Self.udid, "[device]")
        swap(Self.uuid, "[id]")
        swap(Self.mac, "[address]")
        swap(Self.ipv6, "[address]")
        result = Self.replace(Self.ipv4, in: result) { Self.isPrivate(address: $0) ? "[address]" : $0 }
        swap(Self.phone, "[phone]")
        // Teams are told apart, since many signing errors are about two of them.
        var teams = teams
        func nickname(_ team: String) -> String {
            if let known = teams[team] { return known }
            let name = "[team \(teams.count + 1)]"
            teams[team] = name
            return name
        }
        result = Self.replace(Self.namedTeam, in: result) { $0.dropLast(10) + nickname(String($0.suffix(10))) }
        result = Self.replace(Self.team, in: result) { nickname($0) }
        self.teams = teams
        result = Self.replace(Self.longCode, in: result) { Self.looksSecret($0) ? "[removed]" : $0 }
        for name in names {
            result = result.replacingOccurrences(of: name, with: "[name]", options: [.caseInsensitive, .diacriticInsensitive])
        }
        return result
    }

    private static func replace(_ regex: NSRegularExpression, in text: String, with change: (String) -> String) -> String {
        var result = ""
        var place = text.startIndex
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let range = Range(match.range, in: text) else { continue }
            result += text[place..<range.lowerBound]
            result += change(String(text[range]))
            place = range.upperBound
        }
        return result + text[place...]
    }

    /// Keeps the site and the file, and drops the rest: sign-in details can be
    /// in the query, and accounts in the path.
    private static func shorten(address: String) -> String {
        if address.lowercased().hasPrefix("file://") { return address }
        guard let marker = address.range(of: "://") else { return address }
        let scheme = address[..<marker.lowerBound]
        var rest = address[marker.upperBound...]
        if let end = rest.firstIndex(where: { $0 == "?" || $0 == "#" }) { rest = rest[..<end] }
        let parts = rest.split(separator: "/", omittingEmptySubsequences: true)
        guard var host = parts.first.map(String.init) else { return "\(scheme)://" }
        if let at = host.lastIndex(of: "@") { host = String(host[host.index(after: at)...]) }
        guard ["http", "https"].contains(scheme.lowercased()) else { return "\(scheme)://\(host)" }
        guard parts.count > 1, let last = parts.last else { return "\(scheme)://\(host)" }
        let file = last.contains(".") && last.count < 60 ? String(last) : "…"
        return "\(scheme)://\(host)/" + (parts.count > 2 && file != "…" ? "…/" : "") + file
    }

    /// Keeps the part of a path that says which app or library, and drops the
    /// folders before it and the names of the person's own files.
    private static func shorten(path: String) -> String {
        var path = path.removingPercentEncoding ?? path
        var after = ""
        // The end of the last name isn't known when it has spaces: words of the
        // sentence can follow it.
        if let slash = path.lastIndex(of: "/") {
            let tail = path[path.index(after: slash)...]
            if let dot = tail.range(of: "\\.[A-Za-z0-9]{1,10}(?=\\s|$)", options: .regularExpression) {
                after = String(tail[dot.upperBound...])
                path = String(path[..<dot.upperBound])
            } else if path.contains(".app/") || path.contains(".framework/"), let space = tail.firstIndex(of: " ") {
                after = String(tail[space...])
                path = String(path[..<space])
            }
        }
        let parts = path.split(separator: "/").map(String.init)
        if let start = parts.firstIndex(where: { $0.hasSuffix(".app") }) ?? parts.firstIndex(of: "Tweaks") ?? parts.firstIndex(where: { $0.hasSuffix(".framework") }) {
            return "…/" + parts[start...].joined(separator: "/") + after
        }
        let file = parts.last ?? ""
        guard let dot = file.lastIndex(of: "."), dot != file.startIndex else { return "[folder]" + after }
        let kind = file[file.index(after: dot)...].lowercased()
        return (telling.contains(kind) ? "…/" + file : "[file].\(kind)") + after
    }

    private static func shorten(quoted text: String) -> String {
        guard let open = text.first, let close = text.last, let dot = text.lastIndex(of: ".") else { return text }
        let kind = text[text.index(after: dot)...].dropLast().lowercased()
        // "26.2" and "com.example.app" aren't files.
        guard kind.contains(where: \.isLetter), !telling.contains(kind) else { return text }
        let known: Set<String> = ["pdf", "txt", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "pages", "numbers", "key", "jpg", "jpeg", "png", "heic", "gif", "webp", "mov", "mp4", "m4v", "mp3", "m4a", "wav", "zip", "rar", "7z", "p12", "pfx", "mobileprovision", "mobiledevicepairing", "csv", "rtf", "html", "md", "epub", "sav", "gba", "nds", "iso", "rom"]
        return known.contains(kind) ? "\(open)[file].\(kind)\(close)" : text
    }

    /// Addresses at home, and ones that can't be a version number. LocalDevVPN
    /// always uses 10.7.0.x, which helps and tells nothing about a person.
    private static func isPrivate(address: String) -> Bool {
        let parts = address.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4, parts.allSatisfy({ $0 <= 255 }) else { return false }
        if parts[0] == 127 || parts[0] == 0 || (parts[0] == 10 && parts[1] == 7 && parts[2] == 0) { return false }
        return parts[0] == 10 || parts[0] >= 30
    }

    /// Keys and tokens mix letters and digits. Names of code, even long ones, say so at their start.
    private static func looksSecret(_ text: String) -> Bool {
        if text.hasPrefix("s10") || text.hasPrefix("_Z") || text.contains("/") && text.split(separator: "/").allSatisfy({ $0.count < 24 }) { return false }
        let digits = text.filter(\.isNumber).count
        return digits >= 4 && text.contains(where: \.isLetter)
    }
}
