import SwiftUI

/// Kestrel Sign's certificates: as many as you like in the vault, and one in
/// use. The app engine reads the one in use from its own settings, both to
/// sign apps and to check them as they open, so putting a certificate in use
/// copies it there. The others stay only in the Keychain.
@available(iOS 26.0, *)
@MainActor
final class KCertificateStore: ObservableObject {
    static let shared = KCertificateStore()

    @Published private(set) var certificates: [KSignCertificate]
    @Published private(set) var activeID: UUID?
    /// Whether the engine's own copy couldn't be matched or brought in.
    @Published private(set) var engineProblem: String?

    /// The engine's side: stores the certificate in use and tests it.
    let engine = EngineConnection()
    private var refreshing = false

    private init() {
        certificates = KStore.load([KSignCertificate].self, from: "sign-certificates.json") ?? []
        matchActive()
    }

    var active: KSignCertificate? { certificates.first { $0.id == activeID } }

    /// Checks a .p12 and its password, then keeps both in the Keychain.
    @discardableResult
    func add(_ file: Data, password: String) async throws -> KSignCertificate {
        let hash = KP12.hash(file)
        if let known = certificates.first(where: { $0.fileHash == hash }) { throw KSignError.duplicate(known.name) }
        guard file.first == 0x30 else { throw KSignError.notCertificate }
        guard let team = await EngineCertificateImport.teamID(of: file, password: password), !team.isEmpty else {
            throw KSignError.wrongPassword
        }
        let details = await Task.detached(priority: .userInitiated) { KP12.read(file, password: password) }.value
        let certificate = KSignCertificate(name: details?.name ?? "Certificate \(team)", teamID: team, serial: details?.serial,
                                           starts: details?.starts, expires: details?.expires,
                                           fingerprint: details?.fingerprint, fileHash: hash)
        try KCertificateSecrets.save(KCertificateSecret(file: file, password: password), for: certificate.id)
        withAnimation(.snappy) { certificates.append(certificate) }
        save()
        return certificate
    }

    /// Makes a certificate the one apps are signed with.
    func use(_ certificate: KSignCertificate) async throws {
        switch certificate.state {
        case .otherTeam(let kestrel): throw KSignError.otherTeam(certificate: certificate.teamID, kestrel: kestrel)
        case .expired: throw KSignError.expired(certificate.name)
        case .ready, .expiring: break
        }
        let secret = try KCertificateSecrets.load(certificate.id)
        do {
            try await engine.importCertificate(secret.file, password: secret.password)
        } catch {
            throw KSignError.engine(error.localizedDescription)
        }
        withAnimation(.snappy) { matchActive() }
        await engine.checkSetup()
        KSignWarnings.schedule()
        objectWillChange.send()
    }

    func rename(_ certificate: KSignCertificate, to name: String) {
        guard let index = certificates.firstIndex(where: { $0.id == certificate.id }),
              !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        certificates[index].name = name
        save()
    }

    /// Forgets a certificate, and the engine's copy when it is the one in use.
    func remove(_ certificate: KSignCertificate) {
        if certificate.id == activeID { engine.removeCertificate() }
        KCertificateSecrets.delete(certificate.id)
        withAnimation(.snappy) {
            certificates.removeAll { $0.id == certificate.id }
            matchActive()
        }
        save()
        KSignWarnings.schedule()
    }

    /// Follows the engine: a certificate opened from Files or sent by another
    /// app lands there first, so it is brought into the vault.
    func refresh() async {
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        engine.reload()
        matchActive()
        engineProblem = nil
        guard activeID == nil, let file = LCUtils.certificateData(), let password = LCSharedUtils.certificatePassword() else { return }
        do {
            try await add(file, password: password)
            matchActive()
        } catch {
            engineProblem = error.localizedDescription
        }
    }

    private func matchActive() {
        guard LCSharedUtils.certificatePassword() != nil, let file = LCUtils.certificateData() else {
            activeID = nil
            return
        }
        let hash = KP12.hash(file)
        activeID = certificates.first { $0.fileHash == hash }?.id
    }

    private func save() { KStore.save(certificates, to: "sign-certificates.json") }
}
