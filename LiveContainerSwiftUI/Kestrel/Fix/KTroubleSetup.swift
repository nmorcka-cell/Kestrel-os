import SwiftUI
import Metal
import Network

/// What this iPad and this copy of Kestrel OS are like, for the message and the checkup.
@available(iOS 26.0, *)
@MainActor
enum KTroubleSetup {
    nonisolated static var freeBytes: Int64? {
        (try? URL.documentsDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage
    }

    private static var model: String {
        var info = utsname()
        uname(&info)
        let code = withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        let chip = MTLCreateSystemDefaultDevice()?.name.replacingOccurrences(of: " GPU", with: "")
        return "\(UIDevice.current.model) (\([code, chip].compactMap(\.self).joined(separator: ", ")))"
    }

    private static var certificate: String {
        guard LCUtils.hasSigningCertificate else { return "none added" }
        guard let active = KCertificateStore.shared.active else { return "one is in use, but Kestrel Sign can't read its dates" }
        switch active.state {
        case .ready: return active.daysLeft.map { "fine, \($0) days left" } ?? "fine"
        case .expiring(let days): return "fine, \(days) days left"
        case .expired: return "expired"
        case .otherTeam: return "from another team than the one that signed Kestrel OS"
        }
    }

    private static var jit: String {
        switch JITEnablerType.current {
        case .off: KGuest.hasHelper ? "off" : "off (this 1 App ID version can't run built-in JIT)"
        case .BuiltIn: KGuest.hasHelper ? "built-in, turned on" : "built-in is turned on, but this 1 App ID version can't run it"
        default: "through another app"
        }
    }

    static var current: KChatbotMessage.Setup {
        var setup = KChatbotMessage.Setup()
        setup.kestrel = "Kestrel OS \(KUpdater.currentVersion) (build \(KUpdater.currentBuild))" + (KestrelLaunchGuard.safeMode ? ", in safe mode" : "")
        setup.device = model
        setup.system = "\(UIDevice.current.systemName) \(ProcessInfo.processInfo.operatingSystemVersionString.replacingOccurrences(of: "Version ", with: ""))"
        setup.jit = jit
        setup.certificate = certificate
        setup.storage = freeBytes?.formatted(.byteCount(style: .file))
        return setup
    }

    /// Names that must not be in anything that's copied.
    static var privateNames: [String] {
        var names = [UIDevice.current.name, UserDefaults.standard.string(forKey: SettingsKey.deviceName) ?? "", KSignerKeychain.account ?? ""]
        for certificate in KCertificateStore.shared.certificates {
            names.append(certificate.name)
            // "Apple Development: First Last (ABC)" holds the person's name.
            if let colon = certificate.name.firstIndex(of: ":") {
                let person = certificate.name[certificate.name.index(after: colon)...].prefix { $0 != "(" }.trimmingCharacters(in: .whitespaces)
                names.append(person)
                names += person.split(separator: " ").map(String.init)
            }
        }
        if let team = KProfileStore.shared.kestrels?.teamName {
            names.append(team)
            names += team.split(separator: " ").map(String.init)
        }
        // A hidden app's name is nobody's business either.
        for app in DataManager.shared.model.hiddenApps { names += [app.displayName, app.bundleIdentifier] }
        // Words that aren't anyone's name and that the message needs.
        let common: Set<String> = ["kestrel", "os", "ipad", "iphone", "pro", "air", "mini", "apple", "ios", "development", "developer", "distribution", "team", "personal", "certificate"]
        return names.filter { name in
            name.lowercased().split { !$0.isLetter }.contains { !common.contains(String($0)) }
        }
    }
}

/// One line of the checkup.
@available(iOS 26.0, *)
struct KCheck: Identifiable {
    enum Result { case good, note, bad }

    let id: String
    let title: String
    let detail: String
    let result: Result
    var action: KFixAction?

    @MainActor
    static func run() async -> [KCheck] {
        await KCertificateStore.shared.refresh()
        var checks: [KCheck] = []

        if !LCUtils.hasSigningCertificate {
            checks.append(KCheck(id: "certificate", title: "Certificate", detail: "None. Apps can't be signed or opened.", result: .bad, action: .openCertificates))
        } else if let active = KCertificateStore.shared.active {
            switch active.state {
            case .ready: checks.append(KCheck(id: "certificate", title: "Certificate", detail: "Ready to sign", result: .good))
            case .expiring: checks.append(KCheck(id: "certificate", title: "Certificate", detail: active.state.label, result: .note, action: .openCertificates))
            case .expired, .otherTeam: checks.append(KCheck(id: "certificate", title: "Certificate", detail: active.state.label, result: .bad, action: .openCertificates))
            }
        }

        if let date = KProfileStore.shared.kestrels?.expires {
            let days = KSignTime.days(until: date)
            checks.append(KCheck(id: "kestrel", title: "Kestrel OS itself", detail: date < .now ? "Its signature has run out. Refresh it in SideStore." : "Opens for \(days) more day\(days == 1 ? "" : "s"), then needs a refresh in SideStore",
                                 result: date < .now ? .bad : days < 2 ? .note : .good))
        }

        if let free = KTroubleSetup.freeBytes {
            checks.append(KCheck(id: "storage", title: "Free storage", detail: free.formatted(.byteCount(style: .file)), result: free < 1_000_000_000 ? .bad : free < 5_000_000_000 ? .note : .good,
                                 action: free < 5_000_000_000 ? .openStorage : nil))
        }

        let online = await isOnline()
        checks.append(KCheck(id: "internet", title: "Internet", detail: online ? "Connected" : "Not connected", result: online ? .good : .bad))

        // Off is normal, so it's never a warning by itself.
        if JITEnablerType.current == .BuiltIn, !KGuest.hasHelper {
            checks.append(KCheck(id: "jit", title: "JIT", detail: "Turned on, but it can't run in this 1 App ID version", result: .note, action: .openJIT))
        } else {
            checks.append(KCheck(id: "jit", title: "JIT", detail: JITEnablerType.current == .off ? "Off. Most apps don't need it." : "Turned on", result: .good))
        }

        if KestrelLaunchGuard.safeMode {
            checks.append(KCheck(id: "safe", title: "Safe mode", detail: "Kestrel OS closed twice while it was starting, so its desktop is off. Open it again to leave safe mode.", result: .bad))
        }
        return checks
    }

    private static func isOnline() async -> Bool {
        let monitor = NWPathMonitor()
        let (states, sender) = AsyncStream.makeStream(of: Bool.self)
        monitor.pathUpdateHandler = { path in
            sender.yield(path.status == .satisfied)
            sender.finish()
        }
        monitor.start(queue: .global(qos: .userInitiated))
        defer { monitor.cancel() }
        for await state in states { return state }
        return false
    }
}

/// Does what a fix button says. Returns a line to show, or nil when another screen opened.
@available(iOS 26.0, *)
@MainActor
enum KFixRunner {
    /// The buttons that can work right now.
    static func usable(_ actions: [KFixAction], for problem: KProblem) -> [KFixAction] {
        let app = KGuest.find(problem)
        return actions.filter { action in
            if action.needsApp {
                guard let app else { return false }
                switch action {
                case .turnOffTweaks: return !(app.uiTweakFolder ?? "").isEmpty
                case .launchWithJIT: return !app.uiIsJITNeeded
                case .openAppAgain: return !KestrelLaunchGuard.safeMode && !app.uiIsHidden
                default: return true
                }
            }
            // Safe mode has no Kestrel windows to open.
            return action == .openLocalDevVPN || !KestrelLaunchGuard.safeMode
        }
    }

    static func opensScreen(_ action: KFixAction) -> Bool {
        switch action {
        case .signAgain, .turnOffTweaks, .launchWithJIT, .openLocalDevVPN: false
        default: true
        }
    }

    static func run(_ action: KFixAction, for problem: KProblem) async -> String? {
        let bridge = KestrelBridge.shared
        switch action {
        case .openCertificates: bridge.openKestrelApp(.sign, payload: "certificates", newWindow: false)
        case .openSigner: bridge.openKestrelApp(.sign, payload: "sideload", newWindow: false)
        case .openJIT: bridge.openKestrelApp(.settings, payload: "jit", newWindow: false)
        case .openStorage: bridge.openKestrelApp(.settings, payload: "container", newWindow: false)
        case .openAppManager: bridge.openKestrelApp(.settings, payload: "apps", newWindow: false)
        case .openStore: bridge.openKestrelApp(.store, payload: nil, newWindow: false)
        case .openTweaks: bridge.openKestrelApp(.perch, payload: nil, newWindow: false)
        case .openUpdate: bridge.openKestrelApp(.settings, payload: "update", newWindow: false)
        case .openLocalDevVPN:
            guard let url = URL(string: "localdevvpn://enable?scheme=kestrelos") else { return nil }
            return await UIApplication.shared.open(url) ? nil : "LocalDevVPN isn't installed. It's free in the App Store."
        case .signAgain, .turnOffTweaks, .launchWithJIT, .openAppAgain:
            guard let app = KGuest.find(problem) else { return "This app isn't in Kestrel OS any more." }
            return await run(action, on: app)
        }
        return nil
    }

    private static func run(_ action: KFixAction, on app: LCAppModel) async -> String? {
        let name = KGuest.name(of: app)
        switch action {
        case .signAgain:
            guard !app.isAppRunning else { return "\(name) is busy or open. Close it and try again." }
            do {
                try await app.forceResign()
                return "\(name) is signed again. Open it to see if it works."
            } catch {
                return "Signing didn't work: \(error.localizedDescription)"
            }
        case .turnOffTweaks:
            KProblemStore.shared.pauseTweaks(of: app)
            return "\(name) now opens without its own tweaks. Tweaks for all apps still load."
        case .launchWithJIT:
            app.uiIsJITNeeded = true
            return "\(name) asks for JIT from now on."
        case .openAppAgain:
            guard let launcher = KSignQueue.shared.installer else { return "The Home Screen isn't ready yet. Try again in a moment." }
            _ = await launcher.open(app)
            return nil
        default:
            return nil
        }
    }
}
