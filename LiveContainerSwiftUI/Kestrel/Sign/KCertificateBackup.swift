import CommonCrypto
import CryptoKit
import Foundation

/// A file with every certificate and its password, locked with a password of
/// its own: AES-256-GCM, with a key made by PBKDF2 (SHA-256, 600,000 rounds).
@available(iOS 26.0, *)
enum KCertificateBackup {
    static let fileExtension = "kestrelsign"
    static let minimumPassword = 8
    private static let mark = Data("KSIGN1".utf8)
    private static let saltLength = 16
    private static let rounds: UInt32 = 600_000

    private struct Entry: Codable {
        let name: String
        let secret: KCertificateSecret
    }

    @MainActor
    static func make(password: String) async throws -> URL {
        let store = KCertificateStore.shared
        guard !store.certificates.isEmpty else { throw KSignError.backup("There are no certificates to back up.") }
        let entries = try store.certificates.map { Entry(name: $0.name, secret: try KCertificateSecrets.load($0.id)) }
        let plain = try JSONEncoder().encode(entries)
        let locked = try await Task.detached(priority: .userInitiated) { try lock(plain, password: password) }.value
        let url = FileManager.default.temporaryDirectory.appending(path: "Kestrel Certificates.\(fileExtension)")
        try locked.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    /// Puts back the certificates that aren't here yet. Returns how many.
    @MainActor
    static func restore(_ data: Data, password: String) async throws -> Int {
        let plain = try await Task.detached(priority: .userInitiated) { try unlock(data, password: password) }.value
        let entries = try JSONDecoder().decode([Entry].self, from: plain)
        var count = 0
        for entry in entries {
            do {
                let certificate = try await KCertificateStore.shared.add(entry.secret.file, password: entry.secret.password)
                KCertificateStore.shared.rename(certificate, to: entry.name)
                count += 1
            } catch KSignError.duplicate {
                continue
            }
        }
        return count
    }

    private static func lock(_ plain: Data, password: String) throws -> Data {
        var salt = Data(count: saltLength)
        let status = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, saltLength, $0.baseAddress!) }
        guard status == errSecSuccess else { throw KSignError.backup("Couldn't make a safe backup key. Try again.") }
        let box = try AES.GCM.seal(plain, using: key(password, salt: salt), authenticating: mark)
        guard let combined = box.combined else { throw KSignError.backup("Couldn't lock the backup.") }
        return mark + salt + combined
    }

    private static func unlock(_ data: Data, password: String) throws -> Data {
        let data = Data(data)
        guard data.count > mark.count + saltLength + 28, data.prefix(mark.count) == mark else {
            throw KSignError.backup("This isn't a Kestrel certificate backup.")
        }
        let salt = data.subdata(in: mark.count..<mark.count + saltLength)
        let body = data.subdata(in: mark.count + saltLength..<data.count)
        do {
            return try AES.GCM.open(AES.GCM.SealedBox(combined: body), using: key(password, salt: salt), authenticating: mark)
        } catch is CryptoKitError {
            throw KSignError.backup("That password doesn't open this backup, or the file is damaged.")
        }
    }

    private static func key(_ password: String, salt: Data) throws -> SymmetricKey {
        var key = Data(count: kCCKeySizeAES256)
        let text = Array(password.utf8).map { CChar(bitPattern: $0) }
        let status = key.withUnsafeMutableBytes { output in
            salt.withUnsafeBytes { salt in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), text, text.count,
                                     salt.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds,
                                     output.bindMemory(to: UInt8.self).baseAddress, kCCKeySizeAES256)
            }
        }
        guard status == kCCSuccess else { throw KSignError.backup("Couldn't make the backup key.") }
        return SymmetricKey(data: key)
    }
}
