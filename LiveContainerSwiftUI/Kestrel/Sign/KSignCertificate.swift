import CryptoKit
import Foundation
import Security

/// What Kestrel Sign knows about an imported certificate. Nothing secret:
/// the .p12 and its password are in the Keychain (`KCertificateSecrets`).
struct KSignCertificate: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var teamID: String
    var serial: String?
    var starts: Date?
    var expires: Date?
    /// SHA-256 of the certificate itself, which profiles list.
    var fingerprint: String?
    /// SHA-256 of the .p12 file, to tell whether the app engine uses it.
    var fileHash: String
    var added = Date.now

    enum State: Equatable {
        case ready
        case expiring(days: Int)
        case expired
        /// iOS opens only apps signed by the team that signed Kestrel OS.
        case otherTeam(kestrel: String)
    }

    var state: State {
        if let expires, expires < .now { return .expired }
        if let own = LCSharedUtils.teamIdentifier(), own != teamID { return .otherTeam(kestrel: own) }
        if let days = daysLeft, days <= 14 { return .expiring(days: days) }
        return .ready
    }

    var daysLeft: Int? { expires.map(KSignTime.days(until:)) }
}

enum KSignTime {
    static func days(until date: Date) -> Int {
        max(0, Int((date.timeIntervalSinceNow / 86_400).rounded(.down)))
    }
}

/// A .p12 and its password.
struct KCertificateSecret: Codable {
    var file: Data
    var password: String
}

/// Keeps each .p12 with its password in this device's Keychain, readable only
/// while the device is unlocked and never copied to backups or iCloud.
enum KCertificateSecrets {
    private static let service = "kestrelos.sign.certificate"

    static func save(_ secret: KCertificateSecret, for id: UUID) throws {
        let data = try JSONEncoder().encode(secret)
        delete(id)
        var item = query(id)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        item[kSecValueData as String] = data
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw KSignError.keychain(status) }
    }

    static func load(_ id: UUID) throws -> KCertificateSecret {
        var item = query(id)
        item[kSecReturnData as String] = true
        item[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(item as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { throw KSignError.keychain(status) }
        return try JSONDecoder().decode(KCertificateSecret.self, from: data)
    }

    static func delete(_ id: UUID) {
        SecItemDelete(query(id) as CFDictionary)
    }

    private static func query(_ id: UUID) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: id.uuidString]
    }
}

/// Everything that can go wrong in Kestrel Sign, in plain words.
enum KSignError: LocalizedError {
    case wrongPassword
    case notCertificate
    case notProfile
    case duplicate(String)
    case otherTeam(certificate: String, kestrel: String)
    case expired(String)
    case noCertificate
    case keychain(OSStatus)
    case encrypted(String)
    case notReady
    case appOpen(String)
    case notIPA
    case missingFile
    case backup(String)
    case engine(String)

    var errorDescription: String? {
        switch self {
        case .wrongPassword: "That password doesn't open this certificate. Check it and try again. If the file came from a tool that sets no password, leave the box empty."
        case .notCertificate: "This isn't a .p12 certificate file."
        case .notProfile: "This isn't a provisioning profile Kestrel can read."
        case .duplicate(let name): "\(name) is already here."
        case .otherTeam(let certificate, let kestrel): "This certificate is from team \(certificate), but Kestrel OS was signed by team \(kestrel). iOS only opens apps signed by the same team, so it can be stored but not used here. Export the certificate from the SideStore that installed Kestrel OS, or install Kestrel OS again with this certificate's team."
        case .expired(let name): "\(name) has expired. iOS won't open apps signed with it. Get a new one, then add it here."
        case .noCertificate: "There is no signing certificate. Add one under Certificates first."
        case .keychain(let status): "The Keychain didn't answer (\(status)). Unlock your device and try again."
        case .encrypted(let name): "\(name) is still encrypted by the App Store, so it can't be signed or opened here. Kestrel can't remove that encryption. Ask the developer for an unencrypted .ipa."
        case .notReady: "The app engine isn't ready yet. Open the Home Screen once, then try again."
        case .appOpen(let name): "\(name) is open. Close it and try again."
        case .notIPA: "This file has no iOS app inside, so it isn't a working .ipa."
        case .missingFile: "The .ipa file is gone. Import it again."
        case .backup(let reason): reason
        case .engine(let reason): reason
        }
    }
}

/// Reads a .p12 with Apple's own Security framework.
@available(iOS 26.0, *)
enum KP12 {
    struct Details {
        var name: String?
        var serial: String?
        var starts: Date?
        var expires: Date?
        var fingerprint: String?
    }

    /// Nil when Security can't open the file. Some old .p12 files open only
    /// with the signer, so the caller still asks it about the password.
    static func read(_ data: Data, password: String) -> Details? {
        var items: CFArray?
        let options = [kSecImportExportPassphrase as String: password] as CFDictionary
        guard SecPKCS12Import(data as CFData, options, &items) == errSecSuccess,
              let first = (items as? [[String: Any]])?.first,
              let value = first[kSecImportItemIdentity as String] else { return nil }
        // Security promises an identity under this key.
        let identity = value as! SecIdentity
        var certificate: SecCertificate?
        guard SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess, let certificate else { return nil }
        return details(of: certificate)
    }

    static func details(of certificate: SecCertificate) -> Details {
        Details(name: SecCertificateCopySubjectSummary(certificate) as String?,
                serial: (SecCertificateCopySerialNumberData(certificate, nil) as Data?)?.map { String(format: "%02X", $0) }.joined(),
                starts: SecCertificateCopyNotValidBeforeDate(certificate) as Date?,
                expires: SecCertificateCopyNotValidAfterDate(certificate) as Date?,
                fingerprint: hash(SecCertificateCopyData(certificate) as Data))
    }

    static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
