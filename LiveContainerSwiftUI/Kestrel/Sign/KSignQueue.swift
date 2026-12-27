import SwiftUI

/// Choices used while installing, saved under a name.
struct KSignPreset: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    /// Nil signs with the certificate in use.
    var certificateID: UUID?
    /// Replaces an installed copy without asking. Its data always stays.
    var replaces = true
    var needsJIT = false
    var fixesFilePicker = true
    var fixesNotifications = true
    var spoofsSDK = true
    var deletesIPA = false

    static let standard = KSignPreset(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID(), name: "Standard")
}

/// One finished job, for the history.
struct KSignRecord: Codable, Identifiable, Equatable {
    enum Action: String, Codable { case installed, updated, resigned }

    var id = UUID()
    var date = Date.now
    var name: String
    var bundleID: String
    var version: String
    var action: Action
    var succeeded: Bool
    var message: String?
    var certificate: String?
}

/// One thing to sign.
@available(iOS 26.0, *)
struct KSignJob: Identifiable {
    enum Work {
        case install(KIPA)
        case resign(LCAppModel)
    }

    enum State: Equatable {
        case waiting, running, done, stopped
        case failed(String)
    }

    let id = UUID()
    let work: Work
    let preset: KSignPreset
    var state: State = .waiting

    var name: String {
        switch work {
        case .install(let ipa): ipa.name
        case .resign(let app): app.displayName
        }
    }

    var isFinished: Bool { state != .waiting && state != .running }
}

/// Signs and installs one thing after another with the app engine's own
/// installer, which unpacks, patches and signs, and only then swaps an
/// installed copy, so a failure never breaks what was there.
@available(iOS 26.0, *)
@MainActor
final class KSignQueue: ObservableObject {
    static let shared = KSignQueue()

    @Published private(set) var jobs: [KSignJob] = []
    @Published private(set) var progress = 0.0
    @Published private(set) var history: [KSignRecord]
    @Published var presets: [KSignPreset] {
        didSet { KStore.save(presets, to: "sign-presets.json") }
    }
    @Published var presetID: UUID {
        didSet { UserDefaults.standard.set(presetID.uuidString, forKey: Self.presetKey) }
    }

    /// The app engine's installer, handed over by the Home Screen.
    weak var installer: AppLaunchCoordinator?
    private static let presetKey = "kestrel.sign.preset"
    private var runner: Task<Void, Never>?

    private init() {
        history = KStore.load([KSignRecord].self, from: "sign-history.json") ?? []
        let saved = KStore.load([KSignPreset].self, from: "sign-presets.json") ?? []
        presets = saved.isEmpty ? [.standard] : saved
        presetID = UserDefaults.standard.string(forKey: Self.presetKey).flatMap(UUID.init(uuidString:)) ?? KSignPreset.standard.id
    }

    var preset: KSignPreset { presets.first { $0.id == presetID } ?? presets.first ?? .standard }
    var isRunning: Bool { runner != nil }
    var pending: [KSignJob] { jobs.filter { !$0.isFinished } }

    func install(_ items: [KIPA]) {
        // Encrypted ones never get this far; the app list says why.
        add(items.filter { $0.isEncrypted != true }.map { KSignJob(work: .install($0), preset: preset) })
    }

    func resign(_ apps: [LCAppModel]) {
        add(apps.map { KSignJob(work: .resign($0), preset: preset) })
    }

    /// Takes a waiting job out, or stops the install that is running.
    func stop(_ job: KSignJob) {
        guard let index = jobs.firstIndex(where: { $0.id == job.id }) else { return }
        switch jobs[index].state {
        case .waiting: jobs[index].state = .stopped
        case .running: if case .install = job.work { installer?.cancelInstall() }
        default: break
        }
    }

    func clearFinished() {
        withAnimation(.snappy) { jobs.removeAll(where: \.isFinished) }
    }

    func clearHistory() {
        withAnimation(.snappy) { history = [] }
        KStore.save(history, to: "sign-history.json")
    }

    private func add(_ new: [KSignJob]) {
        guard !new.isEmpty else { return }
        withAnimation(.snappy) {
            jobs.removeAll(where: \.isFinished)
            jobs += new
        }
        guard runner == nil else { return }
        runner = Task {
            // Signing stops if the display sleeps and iOS suspends Kestrel.
            let wasOff = UIApplication.shared.isIdleTimerDisabled
            UIApplication.shared.isIdleTimerDisabled = true
            while let index = jobs.firstIndex(where: { $0.state == .waiting }) {
                await run(jobs[index])
            }
            UIApplication.shared.isIdleTimerDisabled = wasOff
            runner = nil
            objectWillChange.send()
        }
    }

    private func set(_ id: UUID, _ state: KSignJob.State) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.snappy) { jobs[index].state = state }
    }

    private func run(_ job: KSignJob) async {
        set(job.id, .running)
        progress = 0
        let meter = watchProgress(of: job)
        defer { meter.cancel() }
        do {
            try await chooseCertificate(for: job.preset)
            let record: KSignRecord?
            switch job.work {
            case .install(let ipa): record = try await install(ipa, preset: job.preset)
            case .resign(let app): record = try await resign(app)
            }
            guard let record else { return set(job.id, .stopped) }
            progress = 1
            note(record)
            set(job.id, .done)
        } catch {
            let message = error.localizedDescription
            note(failure(of: job, message: message))
            set(job.id, .failed(message))
            let isInstall = if case .install = job.work { true } else { false }
            KTrouble.report(.signing, code: "SIGN-FAILED", message: message, app: job.name, doing: "\(isInstall ? "Signing and installing" : "Signing") \(job.name) in Kestrel Sign")
            KNotificationStore.shared.post(.sign, title: "Couldn't sign \(job.name)", body: message)
        }
    }

    private func chooseCertificate(for preset: KSignPreset) async throws {
        let store = KCertificateStore.shared
        if let id = preset.certificateID, id != store.activeID {
            guard let certificate = store.certificates.first(where: { $0.id == id }) else { throw KSignError.noCertificate }
            try await store.use(certificate)
        }
        guard let active = store.active else { throw KSignError.noCertificate }
        if active.state == .expired { throw KSignError.expired(active.name) }
    }

    /// Nil when the person stopped it or chose not to replace the old copy.
    private func install(_ ipa: KIPA, preset: KSignPreset) async throws -> KSignRecord? {
        guard let installer else { throw KSignError.notReady }
        guard FileManager.default.fileExists(atPath: ipa.url.path) else { throw KSignError.missingFile }
        let turn = await installer.claimInstallTurn()
        defer { installer.endInstallTurn(turn) }
        installer.errorMessage = nil
        let outcome = await installer.installLocalIpa(ipa.url, policy: preset.replaces ? .silentUpdate(terminateRunning: true) : .ask)
        let problem = installer.errorMessage
        // Shown here instead of as an alert over the Home Screen.
        installer.errorMessage = nil

        let app: LCAppModel
        let action: KSignRecord.Action
        switch outcome {
        case .added(let new):
            app = new
            action = .installed
            new.appInfo.fixFilePickerNew = preset.fixesFilePicker
            new.appInfo.fixLocalNotification = preset.fixesNotifications
            new.appInfo.spoofSDKVersion = preset.spoofsSDK
            if preset.needsJIT { new.appInfo.isJITNeeded = true }
        case .replaced(let new):
            app = new
            action = .updated
        case .cancelled:
            if let problem { throw KSignError.engine(problem) }
            return nil
        }
        guard app.appInfo.signVerified else {
            throw KSignError.engine(problem ?? "The app was added, but iOS didn't accept its signature. Check the certificate, then sign it again under Installed.")
        }
        if preset.deletesIPA { KIPALibrary.shared.remove(ipa) }
        return KSignRecord(name: ipa.name, bundleID: ipa.bundleID, version: ipa.version, action: action, succeeded: true,
                           message: problem, certificate: KCertificateStore.shared.active?.name)
    }

    private func resign(_ app: LCAppModel) async throws -> KSignRecord {
        guard !app.isAppRunning else { throw KSignError.appOpen(app.displayName) }
        do {
            try await app.forceResign()
        } catch {
            throw KSignError.engine(error.localizedDescription)
        }
        return KSignRecord(name: app.displayName, bundleID: app.bundleIdentifier, version: app.version, action: .resigned,
                           succeeded: true, certificate: KCertificateStore.shared.active?.name)
    }

    private func failure(of job: KSignJob, message: String) -> KSignRecord {
        let certificate = KCertificateStore.shared.active?.name
        switch job.work {
        case .install(let ipa):
            return KSignRecord(name: ipa.name, bundleID: ipa.bundleID, version: ipa.version, action: .installed, succeeded: false, message: message, certificate: certificate)
        case .resign(let app):
            return KSignRecord(name: app.displayName, bundleID: app.bundleIdentifier, version: app.version, action: .resigned, succeeded: false, message: message, certificate: certificate)
        }
    }

    private func note(_ record: KSignRecord) {
        withAnimation(.snappy) { history = Array(([record] + history).prefix(200)) }
        KStore.save(history, to: "sign-history.json")
    }

    private func watchProgress(of job: KSignJob) -> Task<Void, Never> {
        Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let now: Double
                switch job.work {
                case .install: now = Double(self.installer?.installProgress ?? 0)
                case .resign(let app): now = Double(app.signProgress)
                }
                if abs(now - self.progress) > 0.004 { self.progress = min(1, max(0, now)) }
                try? await Task.sleep(for: .milliseconds(150))
            }
        }
    }
}
