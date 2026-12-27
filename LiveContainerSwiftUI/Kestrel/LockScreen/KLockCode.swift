//
//  KLockCode.swift
//  Kestrel OS
//
//  Keeps the lock screen's passcode, doodle and pattern. They unlock Kestrel
//  OS's own lock screen and nothing else: an app can't read or change the
//  iPad's real passcode.
//
import CommonCrypto
import Foundation
import LocalAuthentication
import Security

/// What kind of passcode it is.
enum KCodeKind: String, Codable, CaseIterable, Identifiable {
    case four, six, digits, words

    var id: String { rawValue }

    var name: String {
        switch self {
        case .four: return "4 Digits"
        case .six: return "6 Digits"
        case .digits: return "Any Length of Digits"
        case .words: return "Letters and Numbers"
        }
    }

    /// The length, when it is fixed. The pad then unlocks by itself.
    var length: Int? {
        switch self {
        case .four: return 4
        case .six: return 6
        case .digits, .words: return nil
        }
    }

    var usesKeypad: Bool { self != .words }

    /// Why a new code can't be used, or nil when it can.
    func problem(with code: String) -> String? {
        if self != .words, code.contains(where: { !$0.isASCII || !$0.isNumber }) { return "Use digits only." }
        if let length, code.count != length { return "Use exactly \(length) digits." }
        if code.count < 4 { return "Use at least 4 characters." }
        return nil
    }
}

/// A code kept as a salted, slow hash, so the code itself is never saved.
struct KCodeHash: Codable {
    var salt: Data
    var hash: Data
    var rounds: Int
    /// The salt of a passcode set before Kestrel OS 5.2, which used one round
    /// of SHA-256. It is replaced at the next right entry.
    var oldSalt: String?

    init(_ code: String) {
        var bytes = [UInt8](repeating: 0, count: 16)
        if SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) != errSecSuccess {
            bytes = (0..<16).map { _ in UInt8.random(in: 0...255) }
        }
        salt = Data(bytes)
        rounds = 120_000
        hash = Self.stretch(code, salt: salt, rounds: rounds)
    }

    init(oldSalt: String, oldHash: String) {
        salt = Data()
        rounds = 0
        self.oldSalt = oldSalt
        hash = Data(oldHash.utf8)
    }

    func matches(_ code: String) -> Bool {
        let tried: Data
        if let oldSalt {
            var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
            let text = [UInt8]((oldSalt + code).utf8)
            CC_SHA256(text, CC_LONG(text.count), &digest)
            tried = Data(digest.map { String(format: "%02x", $0) }.joined().utf8)
        } else {
            tried = Self.stretch(code, salt: salt, rounds: rounds)
        }
        guard tried.count == hash.count, !tried.isEmpty else { return false }
        return zip(tried, hash).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }

    private static func stretch(_ code: String, salt: Data, rounds: Int) -> Data {
        let text = Array(code.precomposedStringWithCanonicalMapping.utf8CString.dropLast())
        let salted = [UInt8](salt)
        var out = [UInt8](repeating: 0, count: 32)
        let status = CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), text, text.count, salted, salted.count,
                                          CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(max(1, rounds)), &out, out.count)
        return status == Int32(kCCSuccess) ? Data(out) : Data()
    }
}

/// Everything secret about the lock screen, kept as one Keychain item.
struct KLockSecret: Codable {
    /// Matches a mark in Kestrel's settings. The Keychain outlives the app, so
    /// without the mark (a new install) an old passcode is thrown away and
    /// can't lock anyone out.
    var mark: String
    var kind: KCodeKind
    var code: KCodeHash
    /// The practice drawings of the doodle. A drawing never comes out the same
    /// twice, so it can't be a hash; the Keychain is what keeps it safe.
    var doodles: [KDoodle]?
    var strictness: KDoodleStrictness?
    var pattern: KCodeHash?
    var patternSize: Int?
}

/// The lock screen's passcode, and the quicker ways in that stand on it.
enum KPasscode {
    private static let markKey = "os.passcode.mark"
    private static let fallbackKey = "os.passcode.item"
    private static let wrongKey = "os.passcode.wrong"
    private static let untilKey = "os.passcode.until"
    private static let faceKey = "os.passcode.face"
    private static let service = "app.kestrel.os.lock"
    private static let lock = NSLock()
    private static var cached: KLockSecret?
    private static var didLoad = false

    // MARK: What is set

    static var secret: KLockSecret? {
        lock.lock(); defer { lock.unlock() }
        if !didLoad { cached = load(); didLoad = true }
        return cached
    }

    static var isSet: Bool { secret != nil }
    static var kind: KCodeKind { secret?.kind ?? .six }
    static var hasDoodle: Bool { !(secret?.doodles ?? []).isEmpty }
    static var hasPattern: Bool { secret?.pattern != nil }
    static var patternSize: Int { secret?.patternSize ?? 3 }

    static var usesFace: Bool {
        get { UserDefaults.standard.bool(forKey: faceKey) }
        set { UserDefaults.standard.set(newValue, forKey: faceKey) }
    }

    // MARK: Change it

    /// Sets the passcode. A doodle or pattern stays as it is.
    @discardableResult
    static func set(_ code: String, kind: KCodeKind = .six) -> Bool {
        var next = secret ?? KLockSecret(mark: UUID().uuidString, kind: kind, code: KCodeHash(code))
        next.kind = kind
        next.code = KCodeHash(code)
        clearWrong()
        return keep(next)
    }

    /// Changes the doodle or pattern. Does nothing without a passcode, which
    /// has to be there as the way back in.
    @discardableResult
    static func change(_ edit: (inout KLockSecret) -> Void) -> Bool {
        guard var next = secret else { return false }
        edit(&next)
        return keep(next)
    }

    static func clear() {
        SecItemDelete(query as CFDictionary)
        for key in [markKey, fallbackKey, wrongKey, untilKey, faceKey, "os.passcode.hash", "os.passcode.salt"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        lock.lock(); defer { lock.unlock() }
        cached = nil
        didLoad = true
    }

    // MARK: Try it

    static func check(_ code: String) -> Bool {
        guard let secret else { return true }
        guard waitSeconds == 0 else { return false }
        guard secret.code.matches(code) else { noteWrong(); return false }
        clearWrong()
        if secret.code.oldSalt != nil { change { $0.code = KCodeHash(code) } }
        return true
    }

    static func check(doodle: KDoodle) -> Bool {
        guard let secret, let saved = secret.doodles, !saved.isEmpty, needsCode == false else { return false }
        let limit = (secret.strictness ?? .normal).limit
        let isRight = saved.contains { $0.distance(to: doodle) <= limit }
        if isRight { clearWrong() } else { noteWrong() }
        return isRight
    }

    static func check(pattern: [Int]) -> Bool {
        guard let saved = secret?.pattern, needsCode == false else { return false }
        let isRight = saved.matches(text(pattern))
        if isRight { clearWrong() } else { noteWrong() }
        return isRight
    }

    static func text(_ pattern: [Int]) -> String { pattern.map(String.init).joined(separator: "-") }

    /// After five wrong tries only the passcode works.
    static var needsCode: Bool { wrongTries >= 5 }

    static var wrongTries: Int { UserDefaults.standard.integer(forKey: wrongKey) }

    /// How long until the passcode can be tried again.
    static var waitSeconds: Int {
        let left = UserDefaults.standard.double(forKey: untilKey) - Date().timeIntervalSince1970
        // A wait can't be longer than the longest one, whatever the clock says.
        return left > 0 && left <= 901 ? Int(left.rounded(.up)) : 0
    }

    private static func noteWrong() {
        let tries = wrongTries + 1
        UserDefaults.standard.set(tries, forKey: wrongKey)
        let wait: Double
        switch tries {
        case ..<6: wait = 0
        case 6: wait = 30
        case 7: wait = 60
        case 8: wait = 300
        default: wait = 900
        }
        if wait > 0 { UserDefaults.standard.set(Date().timeIntervalSince1970 + wait, forKey: untilKey) }
    }

    private static func clearWrong() {
        UserDefaults.standard.removeObject(forKey: wrongKey)
        UserDefaults.standard.removeObject(forKey: untilKey)
    }

    // MARK: Face ID

    /// "Face ID", "Touch ID" or nil when the iPad has neither set up.
    static var faceName: String? {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return nil }
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return nil
        }
    }

    /// Asks iPadOS who is there. iPadOS does the looking; Kestrel gets yes or no.
    static func checkFace() async -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = ""
        return (try? await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Unlock Kestrel OS")) ?? false
    }

    // MARK: Keychain

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: "lock"]
    }

    private static func keep(_ next: KLockSecret) -> Bool {
        guard let data = try? JSONEncoder().encode(next) else { return false }
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let defaults = UserDefaults.standard
        if SecItemAdd(item as CFDictionary, nil) == errSecSuccess {
            defaults.removeObject(forKey: fallbackKey)
        } else {
            // Some ways of signing leave an app without a Keychain. The code is
            // still only a hash, but a drawing can't be, so it isn't kept there.
            guard next.doodles == nil else { return false }
            defaults.set(data, forKey: fallbackKey)
        }
        defaults.set(next.mark, forKey: markKey)
        defaults.removeObject(forKey: "os.passcode.hash")
        defaults.removeObject(forKey: "os.passcode.salt")
        lock.lock(); defer { lock.unlock() }
        cached = next
        didLoad = true
        return true
    }

    private static func load() -> KLockSecret? {
        let defaults = UserDefaults.standard
        if let hash = defaults.string(forKey: "os.passcode.hash"), let salt = defaults.string(forKey: "os.passcode.salt") {
            return KLockSecret(mark: UUID().uuidString, kind: .six, code: KCodeHash(oldSalt: salt, oldHash: hash))
        }
        guard let mark = defaults.string(forKey: markKey) else {
            SecItemDelete(query as CFDictionary)
            return nil
        }
        var ask = query
        ask[kSecReturnData as String] = true
        var result: CFTypeRef?
        let found = SecItemCopyMatching(ask as CFDictionary, &result) == errSecSuccess ? result as? Data : nil
        guard let data = found ?? defaults.data(forKey: fallbackKey),
              let saved = try? JSONDecoder().decode(KLockSecret.self, from: data), saved.mark == mark else { return nil }
        return saved
    }
}
