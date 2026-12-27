import SwiftUI
import MetricKit

/// The one way to tell the Troubleshooter that something went wrong. Any part
/// of Kestrel OS can call it, from any thread. Code outside this framework, or
/// in a running app's process, uses `[KSRun reportProblem:]` instead.
enum KTrouble {
    /// - Parameters:
    ///   - code: Short and steady, like "STORE-HTTP". The same code, message and app count as one problem.
    ///   - message: The error as the person sees it. Private details are taken out when it's copied, not here.
    ///   - fix: What to try, if this part knows better than the general rules in KProblemGuide.
    ///   - doing: What was going on, like "Installing Delta".
    static func report(_ area: KProblemArea, code: String, message: String, fix: String? = nil, app: String? = nil,
                       appVersion: String? = nil, bundleID: String? = nil, doing: String? = nil, details: [String] = []) {
        guard #available(iOS 26.0, *) else { return }
        var problem = KProblem(area: area, code: code, message: message)
        problem.fix = fix
        problem.app = app
        problem.appVersion = appVersion
        problem.bundleID = bundleID
        problem.doing = doing
        problem.details = details
        Task { @MainActor in KProblemStore.shared.add(problem) }
    }

    /// The engine shows a launch error in full. What wasn't taken in from the
    /// last run yet, like signing that was cut off, is added here.
    @MainActor
    static func reportLaunch(_ text: String) {
        guard #available(iOS 26.0, *), KProblemStore.shared.match(text) == nil else { return }
        report(KProblemArea.guess(text), code: "LAUNCH-REPORT", message: text)
    }

    /// Opens the Troubleshooter at the newest problem with this message.
    @MainActor
    static func show(_ message: String? = nil) {
        guard #available(iOS 26.0, *) else { return }
        // The alert that asked for this has to be gone first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let match = message.flatMap { KProblemStore.shared.match($0) }
            KestrelBridge.shared.openKestrelApp(.settings, payload: match.map { "fix:\($0.id.uuidString)" } ?? "fix", newWindow: false)
        }
    }
}

/// "Get Help" in an error alert. Safe mode has no window to show it in.
struct KTroubleAlertButton: View {
    let message: String?

    var body: some View {
        if #available(iOS 26.0, *), !KestrelLaunchGuard.safeMode {
            Button("Get Help") { KTrouble.show(message) }
        }
    }
}

extension View {
    /// Tells the Troubleshooter about each error this view shows.
    func reportsTrouble(_ area: KProblemArea, code: String, _ message: String?, app: String? = nil, doing: String? = nil) -> some View {
        onChange(of: message) { _, new in
            guard let new, !new.isEmpty else { return }
            KTrouble.report(area, code: code, message: new, app: app, doing: doing)
        }
    }
}

/// The problems of the last weeks, newest first.
@available(iOS 26.0, *)
@MainActor
final class KProblemStore: ObservableObject {
    static let shared = KProblemStore()

    @Published private(set) var problems: [KProblem]
    /// Apps whose tweaks were turned off here, with the folder to go back to.
    @Published private(set) var pausedTweaks: [String: String]
    private let reports = KSystemCrashReports()
    private var hasStarted = false

    private static let file = "problems.json"
    private static let pausedKey = "kestrel.fix.pausedTweaks"

    private init() {
        problems = (KStore.load([KProblem].self, from: Self.file) ?? []).filter { $0.last > .now.addingTimeInterval(-30 * 86_400) }
        pausedTweaks = UserDefaults.standard.dictionary(forKey: Self.pausedKey) as? [String: String] ?? [:]
    }

    /// Reads how the last runs ended. Runs once, before the engine's own
    /// launch checks, which clear the error an app left.
    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        MXMetricManager.shared.add(reports)
        takeEndedRuns()
        takeReports()
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in KProblemStore.shared.takeReports() }
        }
    }

    private func takeEndedRuns() {
        let launchError = UserDefaults.standard.string(forKey: "error")
        let runs = KSRun.takeEndedRuns().compactMap { KEndedRun($0) }
        var newest: KProblem?
        var usedError = false
        for (index, run) in runs.enumerated() {
            // The engine's error belongs to the last run.
            let error = index == runs.count - 1 ? launchError : nil
            let app = KGuest.find(folder: run.folder)
            guard var problem = run.problem(appName: app.map { KGuest.name(of: $0) }, launchError: error) else { continue }
            if let app { KGuest.fill(&problem, from: app) }
            if let error, run.kind != .kestrel || !run.exception.isEmpty {
                usedError = true
                // It has the list of calls, which the record doesn't.
                if !run.exception.isEmpty { problem.details += error.split(separator: "\n").dropFirst().prefix(10).map(String.init) }
            }
            add(problem)
            newest = problem
        }
        if let launchError, !usedError {
            let last = KSRun.lastApp().flatMap { KEndedRun($0) }
            let app = last.flatMap { KGuest.find(folder: $0.folder) }
            var problem = KProblem(area: .openApp, code: "OPEN-FAILED", message: launchError)
            if let app { KGuest.fill(&problem, from: app) }
            add(problem)
            // The engine shows this one itself.
            newest = nil
        }
        guard let newest, newest.code != "OPEN-FAILED", newest.code != "CRASH-EXCEPTION" else { return }
        let title = KProblemGuide.advice(for: newest, in: KGuest.situation(for: newest)).title
        Task {
            while OSState.shared.isBooting { try? await Task.sleep(for: .seconds(1)) }
            KNotificationStore.shared.post(.settings, title: title, body: "Tap to see what to try.", payload: "fix:" + newest.id.uuidString)
        }
    }

    /// Takes in what other processes of Kestrel OS left.
    func takeReports() {
        for values in KSRun.takeReportedProblems() {
            guard let message = values["message"] as? String, !message.isEmpty else { continue }
            let area = (values["area"] as? String).flatMap(KProblemArea.init(rawValue:)) ?? .other
            var problem = KProblem(area: area, code: values["code"] as? String ?? "UNKNOWN", message: message)
            problem.fix = values["fix"] as? String
            problem.app = values["app"] as? String
            problem.appVersion = values["appVersion"] as? String
            problem.bundleID = values["bundleID"] as? String
            problem.doing = values["doing"] as? String
            problem.details = values["details"] as? [String] ?? []
            if let time = values["time"] as? Double {
                problem.first = Date(timeIntervalSince1970: time)
                problem.last = problem.first
            }
            add(problem)
        }
    }

    func add(_ problem: KProblem) {
        var problem = problem
        // A part that fails in a loop must not fill the list with long texts.
        problem.message = String(problem.message.prefix(4000))
        problem.details = problem.details.prefix(30).map { String($0.prefix(600)) }
        if let index = problems.firstIndex(where: { $0.isSame(as: problem) }) {
            problem.id = problems[index].id
            problem.first = min(problems[index].first, problem.first)
            problem.count = problems[index].count + 1
            problems.remove(at: index)
        }
        problems.insert(problem, at: 0)
        problems = Array(problems.sorted { $0.last > $1.last }.prefix(60))
        save()
        let id = problem.id
        let since = problem.last.addingTimeInterval(-600)
        Task {
            let lines = await Task.detached(priority: .utility) { KTroubleLog.lines(since: since) }.value
            guard !lines.isEmpty, let index = problems.firstIndex(where: { $0.id == id }) else { return }
            problems[index].log = lines
            save()
        }
    }

    /// Adds what iPadOS itself found out about a crash.
    func add(systemReport facts: [String], from start: Date, to end: Date) {
        let window = start.addingTimeInterval(-3600)...max(end, start).addingTimeInterval(3600)
        let marker = "iPadOS's crash report:"
        if let index = problems.firstIndex(where: { [.crash, .kestrel, .signer].contains($0.area) && window.contains($0.last) && !$0.details.contains(marker) }) {
            problems[index].details += [marker] + facts
            save()
        } else {
            var problem = KProblem(area: .kestrel, code: "SYSTEM-REPORT", message: "iPadOS reported a crash. " + (facts.first ?? ""))
            problem.details = [marker] + facts
            problem.first = end
            problem.last = end
            add(problem)
        }
    }

    /// The newest problem that this text is about.
    func match(_ text: String) -> KProblem? {
        problems.first { $0.message == text }
            ?? problems.first { $0.code == "CRASH-EXCEPTION" && $0.message.hasSuffix(String(text.prefix { $0 != "\n" })) }
    }

    func remove(_ problem: KProblem) {
        problems.removeAll { $0.id == problem.id }
        save()
    }

    func clear() {
        problems = []
        save()
    }

    func pauseTweaks(of app: LCAppModel) {
        guard let folder = app.appInfo.relativeBundlePath, let tweaks = app.uiTweakFolder, !tweaks.isEmpty else { return }
        pausedTweaks[folder] = tweaks
        app.uiTweakFolder = nil
        UserDefaults.standard.set(pausedTweaks, forKey: Self.pausedKey)
    }

    func resumeTweaks(ofFolder folder: String) {
        guard let tweaks = pausedTweaks.removeValue(forKey: folder) else { return }
        UserDefaults.standard.set(pausedTweaks, forKey: Self.pausedKey)
        KGuest.find(folder: folder)?.uiTweakFolder = tweaks
    }

    private func save() {
        KStore.save(problems, to: Self.file)
    }
}

/// The apps inside Kestrel OS, as the Troubleshooter needs them.
@available(iOS 26.0, *)
@MainActor
enum KGuest {
    private static var all: [LCAppModel] { DataManager.shared.model.apps + DataManager.shared.model.hiddenApps }

    static func find(folder: String) -> LCAppModel? {
        folder.isEmpty ? nil : all.first { $0.appInfo.relativeBundlePath == folder }
    }

    static func find(_ problem: KProblem) -> LCAppModel? {
        if let folder = problem.appFolder { return find(folder: folder) }
        if let id = problem.bundleID, let app = all.first(where: { $0.appInfo.bundleIdentifier() == id }) { return app }
        guard let name = problem.app else { return nil }
        return DataManager.shared.model.apps.first { $0.displayName == name }
    }

    /// A hidden app stays hidden here too.
    static func name(of app: LCAppModel) -> String {
        app.uiIsHidden ? "A hidden app" : app.displayName
    }

    static func fill(_ problem: inout KProblem, from app: LCAppModel) {
        problem.app = name(of: app)
        problem.appFolder = app.appInfo.relativeBundlePath
        guard !app.uiIsHidden else { return }
        problem.appVersion = app.version
        problem.bundleID = app.bundleIdentifier
    }

    static let hasHelper = FileManager.default.fileExists(atPath: Bundle.main.bundleURL.appending(path: "PlugIns/LiveProcess.appex").path)

    static func situation(for problem: KProblem) -> KProblemGuide.Situation {
        KProblemGuide.Situation(hasCertificate: LCUtils.hasSigningCertificate,
                                hasTweaks: !(find(problem)?.uiTweakFolder ?? "").isEmpty,
                                canUseBuiltInJIT: hasHelper, freeBytes: KTroubleSetup.freeBytes)
    }
}

/// Crash reports iPadOS hands to an app the next time it opens. They say why
/// iPadOS ended a process, which the process itself can't see. iPadOS decides
/// whether and when one comes.
private final class KSystemCrashReports: NSObject, MXMetricManagerSubscriber {
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        guard #available(iOS 26.0, *) else { return }
        for payload in payloads {
            for crash in payload.crashDiagnostics ?? [] {
                var facts: [String] = []
                if let reason = crash.terminationReason { facts.append("Reason: \(reason)") }
                if let type = crash.exceptionType { facts.append("Exception type \(type), code \(crash.exceptionCode?.stringValue ?? "none"), signal \(crash.signal?.stringValue ?? "none")") }
                if let memory = crash.virtualMemoryRegionInfo { facts.append("Memory: \(memory.prefix(300))") }
                facts += Self.calls(in: crash.callStackTree.jsonRepresentation())
                let start = payload.timeStampBegin, end = payload.timeStampEnd, all = facts
                Task { @MainActor in KProblemStore.shared.add(systemReport: all, from: start, to: end) }
            }
        }
    }

    func didReceive(_ payloads: [MXMetricPayload]) {}

    /// The last calls of the thread that crashed, as "library + offset".
    private static func calls(in json: Data) -> [String] {
        guard let tree = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              let stacks = tree["callStacks"] as? [[String: Any]],
              let stack = stacks.first(where: { $0["threadAttributed"] as? Bool == true }) ?? stacks.first else { return [] }
        var frame = (stack["callStackRootFrames"] as? [[String: Any]])?.first
        var calls: [String] = []
        while let current = frame, calls.count < 10 {
            let offset = (current["offsetIntoBinaryTextSegment"] as? NSNumber)?.uint64Value ?? 0
            calls.append("\(calls.count) \(current["binaryName"] as? String ?? "?") + 0x\(String(offset, radix: 16))")
            frame = (current["subFrames"] as? [[String: Any]])?.first
        }
        return calls
    }
}

/// Kestrel OS's own log files.
enum KTroubleLog {
    private static var folder: URL { URL.documentsDirectory.appending(path: "Logs", directoryHint: .isDirectory) }

    private static func tail(of file: URL, bytes: Int) -> String {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return "" }
        defer { try? handle.close() }
        let size = Int((try? handle.seekToEnd()) ?? 0)
        try? handle.seek(toOffset: UInt64(max(0, size - bytes)))
        let text = String(decoding: (try? handle.readToEnd()) ?? Data(), as: UTF8.self)
        // The first line is cut unless the whole file was read.
        return size <= bytes ? text : String(text.drop { $0 != "\n" }.dropFirst())
    }

    private static var files: [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "log" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    static func lines(since: Date) -> [String] {
        files.flatMap { KLogLines.telling(in: tail(of: $0, bytes: 48_000), since: since, limit: 6) }
    }

    /// Writes the longer log to a file the person can share. Private details
    /// are taken out line by line.
    static func export(heading: String, problems: [KProblem], names: [String]) throws -> URL {
        var redactor = KRedactor(names: names)
        var text = "Kestrel OS log, \(Date.now.formatted(date: .abbreviated, time: .shortened))\nPrivate details were taken out.\n\n" + redactor.clean(heading) + "\n"
        for problem in problems.prefix(20) {
            let app = problem.app.map { ", \($0)" } ?? ""
            let lines = ["\n[\(problem.last.formatted(.iso8601))] \(problem.area.title)\(app), \(problem.code), \(problem.count)x", problem.message] + problem.details
            text += lines.map { redactor.clean($0) }.joined(separator: "\n") + "\n"
        }
        for file in files {
            text += "\n==== \(file.lastPathComponent) ====\n"
            text += tail(of: file, bytes: 120_000).split(separator: "\n").map { redactor.clean(String($0)) }.joined(separator: "\n") + "\n"
        }
        let target = FileManager.default.temporaryDirectory.appending(path: "Kestrel OS log.txt", directoryHint: .notDirectory)
        try Data(text.utf8).write(to: target, options: .atomic)
        return target
    }
}
