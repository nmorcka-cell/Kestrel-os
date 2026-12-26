import SwiftUI

/// What a .mobileprovision file says.
struct KProvisioningProfile: Identifiable, Equatable {
    var id: String
    var name: String
    var teamID: String
    var teamName: String?
    var appID: String?
    var created: Date?
    var expires: Date?
    /// Nil when the profile covers any device, as enterprise ones do.
    var deviceCount: Int?
    var entitlements: [String]
    /// SHA-256 of each certificate it allows.
    var certificates: [String]
    var url: URL?
    var isKestrels = false

    var isExpired: Bool { expires.map { $0 < .now } ?? false }

    /// The profile is a signed envelope around a property list. This reads
    /// the list; iOS checks the signature itself when it uses a profile.
    @available(iOS 26.0, *)
    init?(data: Data) {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: data[start.lowerBound..<end.upperBound], format: nil) as? [String: Any],
              let uuid = plist["UUID"] as? String, UUID(uuidString: uuid) != nil,
              let name = plist["Name"] as? String else { return nil }
        let entitlements = plist["Entitlements"] as? [String: Any] ?? [:]
        id = uuid
        self.name = name
        teamID = (plist["TeamIdentifier"] as? [String])?.first ?? ""
        teamName = plist["TeamName"] as? String
        appID = entitlements["application-identifier"] as? String
        created = plist["CreationDate"] as? Date
        expires = plist["ExpirationDate"] as? Date
        deviceCount = plist["ProvisionsAllDevices"] as? Bool == true ? nil : (plist["ProvisionedDevices"] as? [String])?.count ?? 0
        self.entitlements = entitlements.keys.sorted()
        certificates = (plist["DeveloperCertificates"] as? [Data] ?? []).map(KP12.hash)
    }
}

/// The imported profiles, and the one Kestrel OS itself was installed with.
@available(iOS 26.0, *)
@MainActor
final class KProfileStore: ObservableObject {
    static let shared = KProfileStore()

    @Published private(set) var profiles: [KProvisioningProfile] = []
    /// Decides when Kestrel OS itself stops opening: 7 days after signing
    /// with a free Apple Account.
    let kestrels: KProvisioningProfile?

    private static var folder: URL { KStore.folder("Sign/Profiles") }

    private init() {
        kestrels = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { KProvisioningProfile(data: $0) }
            .map { profile in
                var copy = profile
                copy.isKestrels = true
                return copy
            }
        load()
    }

    func add(_ data: Data) throws {
        guard let profile = KProvisioningProfile(data: data) else { throw KSignError.notProfile }
        guard !profiles.contains(where: { $0.id == profile.id }) else { throw KSignError.duplicate(profile.name) }
        try data.write(to: Self.folder.appending(path: profile.id + ".mobileprovision"), options: .atomic)
        withAnimation(.snappy) { load() }
    }

    func remove(_ profile: KProvisioningProfile) {
        guard let url = profile.url else { return }
        try? FileManager.default.removeItem(at: url)
        withAnimation(.snappy) { load() }
    }

    private func load() {
        let files = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? []
        profiles = files.filter { $0.pathExtension == "mobileprovision" }.compactMap { file in
            guard let data = try? Data(contentsOf: file), var profile = KProvisioningProfile(data: data) else { return nil }
            profile.url = file
            return profile
        }
        .sorted { ($0.expires ?? .distantPast) > ($1.expires ?? .distantPast) }
    }
}
