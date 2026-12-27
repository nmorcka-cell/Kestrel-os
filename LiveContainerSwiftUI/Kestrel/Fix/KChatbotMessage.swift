import Foundation

/// Writes the message a person can paste into their AI chatbot.
enum KChatbotMessage {
    /// Facts about this iPad and this copy of Kestrel OS.
    struct Setup: Equatable, Sendable {
        var kestrel = "Kestrel OS"
        var device = "iPad"
        var system = "iPadOS"
        var jit = "not known"
        var certificate = "not known"
        var storage: String?
    }

    /// Long enough to help, short enough for any chat.
    static let limit = 3000

    static func write(for problem: KProblem, advice: KAdvice, setup: Setup, note: String = "", names: [String] = [], timeZone: TimeZone = .current) -> String {
        var redactor = KRedactor(names: names)
        func clean(_ text: String) -> String { redactor.clean(text) }

        let time = DateFormatter()
        time.locale = Locale(identifier: "en_US_POSIX")
        time.timeZone = timeZone
        time.dateFormat = "MMM d, h:mm a"

        var top: [String] = ["Please help me fix an error on my iPad. It happened in Kestrel OS, a sideloaded app that runs other .ipa apps inside itself. It's based on LiveContainer, and my iPad isn't jailbroken."]
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let doing = [note, problem.doing ?? ""].filter { !$0.isEmpty }.map(clean).joined(separator: ". ")
        top.append("What I was doing: \(doing.isEmpty ? "I'm not sure." : cut(doing, to: 400))")
        top.append("What went wrong: \(clean(advice.title)). \(clean(advice.what))")
        if let app = problem.app {
            top.append("App: " + clean([app, problem.appVersion ?? "", problem.bundleID.map { "(\($0))" } ?? ""].filter { !$0.isEmpty }.joined(separator: " ")))
        }
        let times = problem.count > 1 ? ", \(problem.count) times since \(time.string(from: problem.first))" : ""
        top.append("When: \(time.string(from: problem.last))\(times)")
        top.append("Exact error (\(problem.area.title), \(problem.code)):\n\(cut(clean(problem.message), to: 900))")

        var mine = ["My setup:", "- \(setup.kestrel)", "- \(setup.device), \(setup.system)", "- JIT: \(setup.jit)", "- Signing certificate: \(setup.certificate)"]
        if let storage = setup.storage { mine.append("- Free storage: \(storage)") }

        var end: [String] = []
        if !advice.steps.isEmpty {
            end.append("Kestrel OS suggested: " + clean(advice.steps.joined(separator: " ")))
        }
        end.append("My question: what is causing this, and what should I do to fix it, step by step? If you need to know more, tell me exactly what to check. I took private details out of this message, so please don't ask for passwords or codes.")

        let head = top.joined(separator: "\n\n") + "\n\n" + clean(mine.joined(separator: "\n"))
        let tail = end.joined(separator: "\n\n")
        // Facts and log lines get the room that's left.
        var room = limit - head.count - tail.count - 30
        var lines: [String] = []
        let facts = (problem.details + problem.log).map { cut(clean($0), to: 240) }
        for line in facts where room > line.count + 1 && lines.count < 14 {
            lines.append(line)
            room -= line.count + 1
        }
        let log = lines.isEmpty ? "" : "\n\nFrom the log:\n" + lines.joined(separator: "\n")
        return head + log + "\n\n" + tail
    }

    private static func cut(_ text: String, to length: Int) -> String {
        text.count <= length ? text : text.prefix(length - 1) + "…"
    }
}

/// Picks the lines of Kestrel OS's logs that say something about an error.
enum KLogLines {
    private static let words = ["error", "fail", "denied", "crash", "fatal", "invalid", "exception", "unable", "couldn't", "refused", "rejected", "not found", "missing", "revoked", "expired", "timed out", "killing", "guest launch diag"]
    /// Normal lines that hold one of those words.
    private static let noise = ["error=(null)", "error=nil", "failures=0", "failed=0", "snapshot missing"]

    /// The last lines worth reading, oldest first. Lines with a time before `since` are left out.
    static func telling(in log: String, since: Date? = nil, limit: Int = 8) -> [String] {
        let utc = ISO8601DateFormatter()
        let local = DateFormatter()
        local.locale = Locale(identifier: "en_US_POSIX")
        local.dateFormat = "yyyy-MM-dd HH:mm:ss"
        func time(of line: Substring) -> Date? {
            line.first == "[" ? local.date(from: String(line.dropFirst().prefix(19))) : utc.date(from: String(line.prefix(20)))
        }
        var picked: [String] = []
        for line in log.split(separator: "\n", omittingEmptySubsequences: true).reversed() {
            let lower = line.lowercased()
            guard words.contains(where: lower.contains), !noise.contains(where: lower.contains) else { continue }
            if let since, let time = time(of: line), time < since { break }
            let text = line.trimmingCharacters(in: .whitespaces)
            guard !picked.contains(text) else { continue }
            picked.append(text)
            if picked.count == limit { break }
        }
        return picked.reversed()
    }
}
