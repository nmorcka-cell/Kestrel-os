import Foundation

// The Troubleshooter's rules. These files use Foundation only, so
// Scripts/troubleshooter/test.sh can test them without an iPad.

/// The part of Kestrel OS where something went wrong.
enum KProblemArea: String, Codable, CaseIterable, Sendable {
    case install, signing, openApp, crash, jit, store, tweak, widget, terminal, windowsApp, update, signer, kestrel, other

    var title: String {
        switch self {
        case .install: "Installing"
        case .signing: "Signing"
        case .openApp: "Opening apps"
        case .crash: "App crashes"
        case .jit: "JIT"
        case .store: "Kestrel Store"
        case .tweak: "Tweaks"
        case .widget: "Widgets"
        case .terminal: "Terminal"
        case .windowsApp: "Windows programs"
        case .update: "Software Update"
        case .signer: "Home Screen signer"
        case .kestrel: "Kestrel OS"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .install: "square.and.arrow.down"
        case .signing: "signature"
        case .openApp: "app.badge"
        case .crash: "bolt.trianglebadge.exclamationmark"
        case .jit: "bolt.fill"
        case .store: "bag"
        case .tweak: "puzzlepiece.extension"
        case .widget: "widget.small"
        case .terminal: "terminal"
        case .windowsApp: "pc"
        case .update: "arrow.down.circle"
        case .signer: "apps.ipad"
        case .kestrel: "ipad"
        case .other: "exclamationmark.triangle"
        }
    }

    /// The area an error belongs to when the part that showed it didn't say.
    static func guess(_ message: String) -> KProblemArea {
        let text = message.lowercased()
        func has(_ words: String...) -> Bool { words.contains { text.contains($0) } }
        if has("jit") && !has("jit-less", "jitless") { return .jit }
        if has("certificate", "sign", "team id", ".p12") && !has("design", "assign") { return .signing }
        if has("ipa", "install", "download", "plist file", "package") { return .install }
        return .openApp
    }
}

/// One thing that went wrong, kept until it's cleared.
struct KProblem: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var area: KProblemArea
    /// Short and steady, like STORE-HTTP, so the same problem is known again.
    var code: String
    /// The error exactly as it was shown or logged.
    var message: String
    /// What the part that failed suggests, if it knows.
    var fix: String?
    /// What was going on, like "Installing Delta".
    var doing: String?
    var app: String?
    var appVersion: String?
    var bundleID: String?
    /// The app's folder in Kestrel OS, to find it again for a fix.
    var appFolder: String?
    /// Facts about it, like the kind of crash. The advice goes by these too.
    var details: [String] = []
    /// Log lines from the moment it happened. They can be about something else.
    var log: [String] = []
    var first = Date()
    var last = Date()
    var count = 1

    /// The code of a problem the person describes, when there was no error.
    static let noError = "NO-ERROR"

    /// Whether this is the same problem happening again.
    func isSame(as other: KProblem) -> Bool {
        area == other.area && code == other.code && message == other.message && app == other.app
    }
}

/// How a run of an app, or of Kestrel OS, ended. KSRun.m writes these down.
struct KEndedRun: Equatable, Sendable {
    enum Kind: String, Sendable { case kestrel, app, signer }

    var kind: Kind
    var phase: String
    var signal = 0
    var image = ""
    var imageOffset: UInt64 = 0
    var address: UInt64 = 0
    var started = Date()
    var phaseAt = Date()
    var crashedAt: Date?
    var memoryWarning: Date?
    var memoryLeft: UInt64 = 0
    var hasJIT = false
    var folder = ""
    var doing = ""
    var exception = ""
    var reason = ""

    init(kind: Kind, phase: String) {
        self.kind = kind
        self.phase = phase
    }

    init?(_ values: [String: Any]) {
        guard let kind = (values["kind"] as? String).flatMap(Kind.init(rawValue:)), let phase = values["phase"] as? String else { return nil }
        self.init(kind: kind, phase: phase)
        func number(_ key: String) -> NSNumber { values[key] as? NSNumber ?? 0 }
        signal = number("signal").intValue
        image = values["image"] as? String ?? ""
        imageOffset = number("imageOffset").uint64Value
        address = number("address").uint64Value
        started = Date(timeIntervalSince1970: number("started").doubleValue)
        phaseAt = Date(timeIntervalSince1970: number("phaseAt").doubleValue)
        let crashed = number("signalAt").doubleValue
        crashedAt = crashed > 0 ? Date(timeIntervalSince1970: crashed) : nil
        let warned = number("memoryWarning").doubleValue
        memoryWarning = warned > 0 ? Date(timeIntervalSince1970: warned) : nil
        memoryLeft = number("memoryLeft").uint64Value
        hasJIT = number("jit").boolValue
        folder = values["app"] as? String ?? ""
        doing = values["doing"] as? String ?? ""
        exception = values["exception"] as? String ?? ""
        reason = values["reason"] as? String ?? ""
    }

    static func signalName(_ number: Int) -> String {
        switch number {
        case 4: "SIGILL"
        case 5: "SIGTRAP"
        case 6: "SIGABRT"
        case 8: "SIGFPE"
        case 10: "SIGBUS"
        case 11: "SIGSEGV"
        case 12: "SIGSYS"
        default: "signal \(number)"
        }
    }

    /// The problem this run left, or nil when it ended in a normal way.
    /// `launchError` is the text the app engine kept when an app couldn't open.
    func problem(appName: String?, launchError: String? = nil) -> KProblem? {
        let name = kind == .app ? (appName ?? "The app") : (kind == .signer ? "The signer" : "Kestrel OS")
        let seconds = Int(phaseAt.timeIntervalSince(started).rounded())
        var facts: [String] = []
        if !exception.isEmpty { facts.append("Exception: \(exception): \(reason)") }
        if signal != 0 {
            facts.append("Signal: \(signal) (\(Self.signalName(signal))), address 0x\(String(address, radix: 16))")
            if !image.isEmpty { facts.append("Crashed in: \(image) + 0x\(String(imageOffset, radix: 16))") }
        }
        facts.append("JIT in that app: \(hasJIT ? "on" : "off")")
        if let memoryWarning {
            facts.append("Low memory warning \(Int(memoryWarning.timeIntervalSince(started)))s after it started, \(memoryLeft / 1_048_576) MB left")
        }

        let code: String
        let message: String
        if let launchError, kind != .kestrel, exception.isEmpty, signal == 0 {
            code = "OPEN-FAILED"
            message = launchError
        } else if !exception.isEmpty {
            code = "CRASH-EXCEPTION"
            message = "\(name) crashed: \(exception): \(reason)"
        } else if signal != 0 {
            code = "CRASH-SIGNAL-\(signal)"
            message = "\(name) crashed with \(Self.signalName(signal))" + (image.isEmpty ? "." : " in \(image).")
        } else if phase == "quit" {
            // Many apps quit by themselves in normal use. Right after opening, it's a refusal.
            guard kind == .app, seconds < 15 else { return nil }
            code = "QUIT-EARLY"
            message = "\(name) closed itself \(max(1, seconds)) seconds after it opened."
        } else if phase == "starting" {
            guard kind != .kestrel else { return nil }
            code = "CLOSED-STARTING"
            message = "\(name) closed before it showed anything."
        } else if phase == "onScreen" {
            code = memoryWarning == nil ? "CLOSED-SUDDENLY" : "CLOSED-MEMORY"
            message = "\(name) closed suddenly while it was on screen."
        } else {
            return nil
        }
        var problem = KProblem(area: kind == .app ? (code == "OPEN-FAILED" ? .openApp : .crash) : (kind == .signer ? .signer : .kestrel),
                               code: code, message: message)
        problem.app = kind == .app ? appName : nil
        problem.appFolder = kind == .app && !folder.isEmpty ? folder : nil
        problem.doing = kind == .app ? "Using \(name) in Kestrel OS" : (doing.isEmpty ? nil : doing)
        problem.details = facts
        // Without a crash, the last thing known is when it came on screen.
        problem.first = crashedAt ?? phaseAt
        problem.last = problem.first
        return problem
    }
}
