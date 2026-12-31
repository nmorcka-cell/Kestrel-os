// Modified for Kestrel OS V2.1 on 2026-12-31.
import Foundation
import Security
import SQLite3
import SwiftUI

/// An anisette server: it makes the one-time device headers Apple's sign-in
/// asks for.
struct KAnisetteServer: Codable, Identifiable, Equatable, Hashable {
    var name: String
    var address: String
    /// Whether the person added it, so a refresh of the public list keeps it.
    var isCustom: Bool?

    var id: String { address }
    static let standard = KAnisetteServer(name: "SideStore", address: "https://ani.sidestore.io")
}

/// Which anisette the signer uses. The engine reads it as it starts
/// (KSApplySignerSettings in SideStoreHooks.m).
struct KAnisetteChoice: Equatable {
    var onDevice = false
    var server = KAnisetteServer.standard.address
    /// Whether the signer may go on to other servers in the list by itself.
    var tryOthers = false
}

/// Puts apps on the iPad's own Home Screen. The work is done by SideStore's
/// open-source engine, which comes inside Kestrel OS and opens in Kestrel's
/// place; this is what Kestrel Sign knows about it and hands to it.
@available(iOS 26.0, *)
@MainActor
final class KSigner: ObservableObject {
    static let shared = KSigner()

    enum Pairing: Equatable { case none, remote, lockdown }

    @Published private(set) var account: String?
    @Published private(set) var hasCertificate = false
    @Published private(set) var pairing: Pairing = .none
    @Published private(set) var isTunnelUp = false
    @Published private(set) var servers: [KAnisetteServer]
    @Published private(set) var choice: KAnisetteChoice
    @Published private(set) var isBusy = false

    private nonisolated static let choiceKey = "kestrel.signer.anisette"
    private static let warnedKey = "kestrel.signer.warned"
    private nonisolated static let listURL = "https://servers.sidestore.io/servers.json"

    private init() {
        servers = KStore.load([KAnisetteServer].self, from: "sign-anisette.json") ?? [.standard]
        choice = Self.savedChoice() ?? KAnisetteChoice()
    }

    var isAvailable: Bool { ZCSideStoreSupport.isAvailable }
    var isSignedIn: Bool { account != nil }
    var server: KAnisetteServer { servers.first { $0.address == choice.server } ?? KAnisetteServer(name: choice.server, address: choice.server) }

    /// Whether the person has read what signing in can do to certificates.
    static var hasWarned: Bool {
        get { UserDefaults.standard.bool(forKey: warnedKey) }
        set { UserDefaults.standard.set(newValue, forKey: warnedKey) }
    }

    /// Reads where things stand. The engine changes all of it while it runs.
    func refresh() {
        account = KSignerKeychain.account
        hasCertificate = KSignerKeychain.has("signingCertificate")
        pairing = Self.findPairing()
        isTunnelUp = KTunnel.isUp
        if let saved = Self.savedChoice() { choice = saved }
        SigningWidgetState.shared.reload()
    }

    // MARK: Opening the engine

    /// Opens the engine, with an .ipa to sign and install if there is one.
    func open(installing ipa: URL? = nil, as edits: KEntitlementEdits = KEntitlementEdits()) async throws {
        guard let coordinator = KSignQueue.shared.installer else { throw KSignError.notReady }
        guard !isBusy else { throw KSignError.engine("The signer is already opening.") }
        isBusy = true
        defer { isBusy = false }
        Self.hasWarned = true
        var copy: URL?
        if let ipa {
            copy = try await Task.detached(priority: .userInitiated) { try Self.handOver(ipa, edits) }.value
        }
        coordinator.errorMessage = nil
        await coordinator.openSideStore(urlStr: copy?.absoluteString)
        if let message = coordinator.errorMessage {
            coordinator.errorMessage = nil
            throw KSignError.engine(message)
        }
    }

    /// Everything the engine needs in place before it starts, whatever opened
    /// it: the anisette choice, and the server list it looks the choice up in.
    static func prepare() {
        if savedChoice() == nil { save(KAnisetteChoice()) }
        writeServerFiles(KStore.load([KAnisetteServer].self, from: "sign-anisette.json") ?? [.standard])
    }

    /// The engine runs after this process has ended, so it gets a copy of the
    /// file. Copies left by earlier hand-overs go first.
    private nonisolated static func handOver(_ ipa: URL, _ edits: KEntitlementEdits) throws -> URL {
        let fm = FileManager.default
        guard fm.fileExists(atPath: ipa.path) else { throw KSignError.missingFile }
        let folder = fm.temporaryDirectory
        for old in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where old.lastPathComponent.hasPrefix("SideStoreInstall-") {
            try? fm.removeItem(at: old)
        }
        let copy = folder.appending(path: "SideStoreInstall-\(UUID().uuidString).ipa", directoryHint: .notDirectory)
        if edits.isEmpty {
            try fm.copyItem(at: ipa, to: copy)
        } else {
            try KEntitlements.write(edits, from: ipa, to: copy)
        }
        return copy
    }

    // MARK: Anisette

    func use(_ new: KAnisetteChoice) {
        choice = new
        Self.save(new)
        Self.writeServerFiles(servers)
    }

    /// Adds a server after it has answered like an anisette server.
    func add(name: String, address: String) async throws {
        let address = try Self.clean(address)
        guard !servers.contains(where: { $0.address == address }) else { throw KSignError.duplicate(address) }
        _ = try await Self.test(address)
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        servers.append(KAnisetteServer(name: trimmed.isEmpty ? (URL(string: address)?.host() ?? address) : trimmed, address: address, isCustom: true))
        keepServers()
    }

    func remove(_ server: KAnisetteServer) {
        servers.removeAll { $0.address == server.address }
        if servers.isEmpty { servers = [.standard] }
        if !servers.contains(where: { $0.address == choice.server }) { choice.server = servers[0].address }
        use(choice)
        keepServers()
    }

    /// Gets SideStore's public list of servers again. Added ones stay.
    func updateServers() async throws {
        guard let url = URL(string: Self.listURL) else { return }
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15))
        struct List: Decodable { var servers: [KAnisetteServer] }
        guard (response as? HTTPURLResponse)?.statusCode == 200, let list = try? JSONDecoder().decode(List.self, from: data) else {
            throw KSignError.engine("The server list couldn't be read. Try again later.")
        }
        let known = list.servers.compactMap { server in
            (try? Self.clean(server.address)).map { _ in KAnisetteServer(name: server.name, address: server.address) }
        }
        guard !known.isEmpty else { throw KSignError.engine("The server list is empty right now.") }
        let own = servers.filter { mine in (mine.isCustom == true || mine.address == choice.server) && !known.contains { $0.address == mine.address } }
        servers = known + own
        keepServers()
    }

    /// Asks a server who it is, and says how long that took in milliseconds.
    nonisolated static func test(_ address: String) async throws -> Int {
        guard let url = URL(string: address + (address.hasSuffix("/") ? "" : "/") + "v3/client_info") else { throw KSignError.engine("This isn't a web address.") }
        let start = ContinuousClock.now
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10))
        } catch {
            throw KSignError.engine("The server didn't answer.")
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let info = try? JSONSerialization.jsonObject(with: data) as? [String: Any], info["client_info"] != nil else {
            throw KSignError.engine("This server answers, but not like an anisette v3 server.")
        }
        let time = start.duration(to: .now).components
        return Int(time.seconds) * 1000 + Int(time.attoseconds / 1_000_000_000_000_000)
    }

    /// Only https, except for a server in the person's own network.
    private nonisolated static func clean(_ text: String) throws -> String {
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "https://" + text }
        while text.hasSuffix("/") { text.removeLast() }
        guard let url = URL(string: text), let host = url.host(), !host.isEmpty, url.query() == nil, url.user() == nil else {
            throw KSignError.engine("This isn't a web address.")
        }
        let isHome = host.hasSuffix(".local") || host.hasPrefix("192.168.") || host.hasPrefix("10.") || host == "localhost" || host == "127.0.0.1"
        guard url.scheme == "https" || (url.scheme == "http" && isHome) else {
            throw KSignError.engine("Use an address that starts with https. Plain http works only for a server in your own network.")
        }
        return text
    }

    private func keepServers() {
        KStore.save(servers, to: "sign-anisette.json")
        Self.writeServerFiles(servers)
    }

    private nonisolated static func savedChoice() -> KAnisetteChoice? {
        guard let saved = UserDefaults.standard.dictionary(forKey: choiceKey), let server = saved["server"] as? String else { return nil }
        return KAnisetteChoice(onDevice: saved["onDevice"] as? Bool ?? false, server: server, tryOthers: saved["tryOthers"] as? Bool ?? false)
    }

    private nonisolated static func save(_ choice: KAnisetteChoice) {
        UserDefaults.standard.set(["onDevice": choice.onDevice, "server": choice.server, "tryOthers": choice.tryOthers,
                                   "stamp": Date.now.timeIntervalSince1970] as [String: Any], forKey: choiceKey)
    }

    /// The engine finds the chosen server by its place in this file, and would
    /// use the first one for an address that isn't in it.
    private nonisolated static func writeServerFiles(_ servers: [KAnisetteServer]) {
        var list = servers
        if let chosen = savedChoice()?.server, !list.contains(where: { $0.address == chosen }) {
            list.append(KAnisetteServer(name: chosen, address: chosen))
        }
        let items: [[String: Any]] = list.map { ["name": $0.name, "address": $0.address, "isHidden": false] }
        let raw: [String: Any] = ["servers": list.map { ["name": $0.name, "address": $0.address] }]
        let home = ZCSideStoreSupport.containerURL
        let support = home.appending(path: "Library/Application Support/SideStore", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        if let data = try? JSONSerialization.data(withJSONObject: items, options: .prettyPrinted) {
            try? data.write(to: documents.appending(path: "anisette-servers.json"), options: .atomic)
            try? data.write(to: support.appending(path: "anisette-servers-backup.json"), options: .atomic)
        }
        if let data = try? JSONSerialization.data(withJSONObject: raw) {
            try? data.write(to: support.appending(path: "raw-imported-backup.json"), options: .atomic)
        }
    }

    // MARK: Pairing file

    private nonisolated static var documents: URL { ZCSideStoreSupport.containerURL.appending(path: "Documents", directoryHint: .isDirectory) }
    private nonisolated static var remoteFile: URL { documents.appending(path: "PairingFile_RemoteRP.plist") }
    private nonisolated static var lockdownFile: URL { documents.appending(path: "PairingFile_Lockdown.plist") }

    /// Whether the JIT page has a pairing file the signer could use too.
    var canUseJITPairing: Bool { pairing == .none && FileManager.default.fileExists(atPath: ZCJITModule.pairingImportURL.path) }

    func importPairing(from url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let plist = try? PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any] else {
            throw KSignError.engine("This isn't a pairing file.")
        }
        let target: URL
        if KV2Rules.pairingType(plist) == "remote" {
            target = Self.remoteFile
        } else if KV2Rules.pairingType(plist) == "lockdown" {
            target = Self.lockdownFile
        } else {
            throw KSignError.engine("This file has no pairing keys in it. Make a new one with iloader on a computer.")
        }
        // The engine reads it as text.
        let xml = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try FileManager.default.createDirectory(at: Self.documents, withIntermediateDirectories: true)
        try xml.write(to: target, options: [.atomic, .completeFileProtection])
        pairing = Self.findPairing()
    }

    func removePairing() {
        for file in [Self.remoteFile, Self.lockdownFile] { try? FileManager.default.removeItem(at: file) }
        pairing = Self.findPairing()
    }

    private static func findPairing() -> Pairing {
        func isThere(_ url: URL) -> Bool { ((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) > 0 }
        return isThere(remoteFile) ? .remote : isThere(lockdownFile) ? .lockdown : .none
    }

    // MARK: Certificate and account

    /// Gives the engine the certificate Kestrel Sign has in use. When it is
    /// still good at Apple, the engine signs with it and makes or revokes none.
    func shareCertificate() throws {
        guard let active = KCertificateStore.shared.active else { throw KSignError.noCertificate }
        let secret = try KCertificateSecrets.load(active.id)
        try KSignerKeychain.set(secret.file, for: "signingCertificate")
        try KSignerKeychain.set(Data(secret.password.utf8), for: "signingCertificatePassword")
        refresh()
    }

    /// Takes everything about the account off this device: the Apple Account
    /// address, password and session, the engine's certificate copies and the
    /// anisette identity.
    func signOut() throws {
        try KSignerKeychain.removeAll()
        Self.deactivateAccount()
        for folder in ["Documents/ConsoleLogs", "Documents/Logs", "Library/Caches"] {
            try? FileManager.default.removeItem(at: ZCSideStoreSupport.containerURL.appending(path: folder, directoryHint: .isDirectory))
        }
        refresh()
    }

    /// A new anisette identity, for when Apple refuses the old one. Apple will
    /// ask for a code again at the next sign-in.
    func resetAnisette() throws {
        try KSignerKeychain.remove("adiPb")
    }

    /// The engine's database also marks who is signed in.
    private static func deactivateAccount() {
        let file = databaseFile
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        guard sqlite3_open_v2(file.path, &database, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else { return }
        for query in ["UPDATE ZACCOUNT SET ZISACTIVEACCOUNT = 0", "UPDATE ZTEAM SET ZISACTIVETEAM = 0"] {
            sqlite3_exec(database, query, nil, nil, nil)
        }
    }

    static var databaseFile: URL {
        var folder = ZCSideStoreSupport.containerURL.appending(path: "SignerData", directoryHint: .isDirectory)
        if let group = LCSharedUtils.appGroupID(), !group.hasPrefix("group.com.SideStore.SideStore"), let path = LCSharedUtils.appGroupPath() { folder = path }
        return folder.appending(path: "Database/SideStore.sqlite")
    }
}

/// What the engine keeps in the Keychain. Kestrel Sign reads only the account
/// address and whether things are there, never the password or the session.
enum KSignerKeychain {
    /// The name the engine goes by inside Kestrel OS, then its own.
    private static let services = ["app.reiko.zcontainer", "com.SideStore.SideStore"]

    /// The signed-in address, mostly hidden.
    static var account: String? {
        guard has("appleIDPassword") || has("appleIDXcodeToken") else { return nil }
        for service in services {
            var item = query(service, "appleIDEmailAddress")
            item[kSecReturnData as String] = true
            item[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: CFTypeRef?
            guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess, let data = result as? Data,
                  let address = String(data: data, encoding: .utf8), !address.isEmpty else { continue }
            guard let at = address.firstIndex(of: "@") else { return String(address.prefix(2)) + "•••" }
            return String(address[..<at].prefix(2)) + "•••" + String(address[at...])
        }
        return nil
    }

    static func has(_ key: String) -> Bool {
        services.contains { service in
            var item = query(service, key)
            item[kSecMatchLimit as String] = kSecMatchLimitOne
            return SecItemCopyMatching(item as CFDictionary, nil) == errSecSuccess
        }
    }

    /// Saved the way the engine saves its own items, so it finds them.
    static func set(_ value: Data, for key: String) throws {
        try remove(key)
        var item = query(services[0], key)
        item[kSecAttrSynchronizable as String] = true
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        item[kSecValueData as String] = value
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw KSignError.keychain(status) }
    }

    static func remove(_ key: String) throws {
        for service in services { try delete(query(service, key)) }
    }

    static func removeAll() throws {
        for service in services { try delete(query(service, nil)) }
    }

    private static func delete(_ query: [String: Any]) throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KSignError.keychain(status) }
    }

    private static func query(_ service: String, _ key: String?) -> [String: Any] {
        var item: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: service,
                                   kSecAttrSynchronizable as String: kSecAttrSynchronizableAny]
        if let key { item[kSecAttrAccount as String] = key }
        return item
    }
}

/// Whether LocalDevVPN's loopback is up: the engine reaches the iPad's own
/// install service through it.
enum KTunnel {
    static var isUp: Bool {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return false }
        defer { freeifaddrs(first) }
        var next = first
        while let entry = next {
            defer { next = entry.pointee.ifa_next }
            guard String(cString: entry.pointee.ifa_name).hasPrefix("utun"), let address = entry.pointee.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            if String(cString: host).hasPrefix("10.7.") { return true }
        }
        return false
    }
}
