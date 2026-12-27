//
//  KKeyStore.swift
//  Kestrel OS
//
//  Keyring's sign-in codes and passwords. Each one is its own item in the
//  iPad's Keychain, stays on this iPad and never goes into a backup file.
//
import CryptoKit
import Foundation
import Security
import UIKit

/// Six digits that change every 30 seconds (RFC 6238).
struct KOneTimeCode: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable { case sha1 = "SHA1", sha256 = "SHA256", sha512 = "SHA512" }

    var secret: Data
    var digits = 6
    var period = 30
    var kind = Kind.sha1

    func code(at date: Date) -> String {
        var counter = UInt64(max(0, date.timeIntervalSince1970) / Double(period)).bigEndian
        let message = Data(bytes: &counter, count: 8), key = SymmetricKey(data: secret)
        let mac: [UInt8] = switch kind {
        case .sha1: Array(HMAC<Insecure.SHA1>.authenticationCode(for: message, using: key))
        case .sha256: Array(HMAC<SHA256>.authenticationCode(for: message, using: key))
        case .sha512: Array(HMAC<SHA512>.authenticationCode(for: message, using: key))
        }
        let start = Int(mac[mac.count - 1] & 15)
        let number = (UInt32(mac[start] & 127) << 24) | (UInt32(mac[start + 1]) << 16) | (UInt32(mac[start + 2]) << 8) | UInt32(mac[start + 3])
        let limit = (0..<digits).reduce(UInt32(1)) { value, _ in value &* 10 }
        let text = String(digits < 10 ? number % limit : number)
        return String(repeating: "0", count: max(0, digits - text.count)) + text
    }

    func left(at date: Date) -> Double {
        Double(period) - date.timeIntervalSince1970.truncatingRemainder(dividingBy: Double(period))
    }

    // MARK: Base 32

    private static let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")

    static func decode(_ text: String) -> Data? {
        var bits = 0, value = 0, out = Data()
        for letter in text.uppercased() where !" -=\n\t".contains(letter) {
            guard let index = letters.firstIndex(of: letter) else { return nil }
            value = (value << 5) | index
            bits += 5
            if bits >= 8 {
                bits -= 8
                out.append(UInt8((value >> bits) & 255))
                value &= (1 << bits) - 1
            }
        }
        return out.isEmpty ? nil : out
    }

    static func encode(_ data: Data) -> String {
        var bits = 0, value = 0, out = ""
        for byte in data {
            value = (value << 8) | Int(byte)
            bits += 8
            while bits >= 5 {
                bits -= 5
                out.append(letters[(value >> bits) & 31])
            }
            value &= (1 << bits) - 1
        }
        if bits > 0 { out.append(letters[(value << (5 - bits)) & 31]) }
        return out
    }
}

struct KKey: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var user = ""
    var password = ""
    var site = ""
    var note = ""
    var code: KOneTimeCode?
    var changed = Date()

    /// Reads an otpauth:// link, which is what a sign-in QR code holds.
    init?(link: String) {
        guard let parts = URLComponents(string: link.trimmingCharacters(in: .whitespacesAndNewlines)), parts.scheme?.lowercased() == "otpauth",
              parts.host?.lowercased() == "totp" else { return nil }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name.lowercased()] = item.value }
        guard let secret = values["secret"].flatMap(KOneTimeCode.decode) else { return nil }
        let label = parts.path.split(separator: "/").joined(separator: "/")
        let halves = label.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        name = values["issuer"] ?? (halves.count > 1 ? halves[0] : label)
        user = halves.count > 1 ? halves[1] : (values["issuer"] == nil ? "" : label)
        let digits = Int(values["digits"] ?? "") ?? 6, period = Int(values["period"] ?? "") ?? 30
        guard (6...8).contains(digits), (5...300).contains(period) else { return nil }
        code = KOneTimeCode(secret: secret, digits: digits, period: period, kind: .init(rawValue: (values["algorithm"] ?? "SHA1").uppercased()) ?? .sha1)
    }

    init() {}

    /// The same link again, for moving to another app.
    var link: String? {
        guard let code else { return nil }
        var parts = URLComponents()
        parts.scheme = "otpauth"
        parts.host = "totp"
        parts.path = "/" + (user.isEmpty ? name : "\(name):\(user)")
        parts.queryItems = [URLQueryItem(name: "secret", value: KOneTimeCode.encode(code.secret)), URLQueryItem(name: "issuer", value: name),
                            URLQueryItem(name: "algorithm", value: code.kind.rawValue), URLQueryItem(name: "digits", value: String(code.digits)),
                            URLQueryItem(name: "period", value: String(code.period))]
        return parts.string
    }
}

@available(iOS 26.0, *)
@MainActor
final class KKeyStore: ObservableObject {
    static let shared = KKeyStore()
    @Published private(set) var keys: [KKey] = []
    @Published var isOpen = false
    @Published var problem: String?
    private static let service = "app.kestrel.os.keyring"

    private static func query(_ id: UUID? = nil) -> [String: Any] {
        var query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
        if let id { query[kSecAttrAccount as String] = id.uuidString }
        return query
    }

    func load() {
        var ask = Self.query()
        ask[kSecReturnData as String] = true
        ask[kSecReturnAttributes as String] = true
        ask[kSecMatchLimit as String] = kSecMatchLimitAll
        var result: CFTypeRef?
        let status = SecItemCopyMatching(ask as CFDictionary, &result)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            problem = "The Keychain can't be read right now (\(status))."
            return
        }
        let rows = result as? [[String: Any]] ?? []
        keys = rows.compactMap { $0[kSecValueData as String] as? Data }.compactMap { try? JSONDecoder().decode(KKey.self, from: $0) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func close() {
        keys = []
        isOpen = false
    }

    @discardableResult
    func save(_ key: KKey) -> Bool {
        var key = key
        key.changed = Date()
        guard let data = try? JSONEncoder().encode(key) else { return false }
        // Update first: deleting and adding could lose it if the add fails.
        var status = SecItemUpdate(Self.query(key.id) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = Self.query(key.id)
            item[kSecValueData as String] = data
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else {
            problem = "Couldn't save it in the Keychain (\(status))."
            return false
        }
        load()
        return true
    }

    func delete(_ key: KKey) {
        SecItemDelete(Self.query(key.id) as CFDictionary)
        load()
    }

    /// Copies something secret for one minute, on this iPad only.
    static func copy(_ text: String) {
        UIPasteboard.general.setItems([["public.utf8-plain-text": text]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)])
        KDevice.tap()
    }
}

/// Makes passwords.
enum KPasswordMint {
    static func password(length: Int, digits: Bool, signs: Bool) -> String {
        // Without letters that look alike.
        let sets = ["abcdefghijkmnpqrstuvwxyz", "ABCDEFGHJKLMNPQRSTUVWXYZ"] + (digits ? ["23456789"] : []) + (signs ? ["!#$%&*+-=?@_"] : [])
        var generator = SystemRandomNumberGenerator()
        let every = Array(sets.joined())
        var out = sets.compactMap { $0.randomElement(using: &generator) }
        while out.count < length { if let next = every.randomElement(using: &generator) { out.append(next) } }
        return String(out.prefix(max(length, 4)).shuffled(using: &generator))
    }
}
