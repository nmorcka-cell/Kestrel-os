// Modified for Kestrel OS V2.1 on 2026-12-31.
import Foundation
import SQLite3
import SwiftUI

/// Something an app can ask iOS for in its signature. iOS grants it only when
/// the app ID's profile from Apple has it too.
struct KEntitlement: Identifiable, Hashable {
    enum Tier {
        /// Apple gives it to free accounts, and the signer asks for it.
        case everyone
        /// Apple gives it to free accounts, but the signer can't ask for it.
        case unasked
        /// Apple keeps it for paid accounts. The signer asks for it by the name
        /// Apple uses.
        case paid
        /// Apple keeps it for paid accounts, and the signer may not get it.
        case paidUnsure
    }

    let key: String
    let title: String
    let tier: Tier

    var id: String { key }

    static let gameCenter = "com.apple.developer.game-center"
    static let push = "aps-environment"
    static let appGroups = "com.apple.security.application-groups"

    /// Who gets what follows Apple's list "Supported capabilities (iOS)", as it
    /// was on December 27, 2026. What the signer asks for follows SideSign's
    /// Feature.swift, which the packed engine uses.
    static let known: [KEntitlement] = [
        .init(key: appGroups, title: "App groups", tier: .everyone),
        .init(key: "keychain-access-groups", title: "Keychain sharing", tier: .everyone),
        .init(key: "inter-app-audio", title: "Inter-App Audio", tier: .everyone),
        .init(key: "com.apple.developer.default-data-protection", title: "Data protection", tier: .unasked),
        .init(key: "com.apple.developer.healthkit", title: "HealthKit", tier: .unasked),
        .init(key: "com.apple.developer.healthkit.access", title: "HealthKit records", tier: .unasked),
        .init(key: "com.apple.developer.healthkit.background-delivery", title: "HealthKit in the background", tier: .unasked),
        .init(key: "com.apple.developer.homekit", title: "HomeKit", tier: .unasked),
        .init(key: "com.apple.external-accessory.wireless-configuration", title: "Wireless Accessory Configuration", tier: .unasked),
        .init(key: gameCenter, title: "Game Center", tier: .paid),
        .init(key: push, title: "Push notifications", tier: .paid),
        .init(key: "com.apple.developer.networking.wifi-info", title: "Access Wi-Fi information", tier: .paidUnsure),
        .init(key: "com.apple.developer.devicecheck.appattest-environment", title: "App Attest", tier: .paidUnsure),
        .init(key: "com.apple.developer.in-app-payments", title: "Apple Pay", tier: .paidUnsure),
        .init(key: "com.apple.developer.associated-domains", title: "Associated domains", tier: .paidUnsure),
        .init(key: "com.apple.developer.authentication-services.autofill-credential-provider", title: "AutoFill credential provider", tier: .paidUnsure),
        .init(key: "com.apple.developer.ClassKit-environment", title: "ClassKit", tier: .paidUnsure),
        .init(key: "com.apple.developer.usernotifications.communication", title: "Communication Notifications", tier: .paidUnsure),
        .init(key: "com.apple.developer.kernel.extended-virtual-addressing", title: "Extended Virtual Addressing", tier: .paidUnsure),
        .init(key: "com.apple.developer.user-fonts", title: "Fonts", tier: .paidUnsure),
        .init(key: "com.apple.developer.group-session", title: "Group Activities", tier: .paidUnsure),
        .init(key: "com.apple.developer.networking.HotspotConfiguration", title: "Hotspot", tier: .paidUnsure),
        .init(key: "com.apple.developer.icloud-services", title: "iCloud", tier: .paidUnsure),
        .init(key: "com.apple.developer.icloud-container-identifiers", title: "iCloud containers", tier: .paidUnsure),
        .init(key: "com.apple.developer.ubiquity-container-identifiers", title: "iCloud documents", tier: .paidUnsure),
        .init(key: "com.apple.developer.ubiquity-kvstore-identifier", title: "iCloud key-value storage", tier: .paidUnsure),
        .init(key: "com.apple.developer.kernel.increased-debugging-memory-limit", title: "Increased Debugging Memory Limit", tier: .paidUnsure),
        .init(key: "com.apple.developer.networking.multipath", title: "Multipath", tier: .paidUnsure),
        .init(key: "com.apple.developer.nfc.readersession.formats", title: "NFC Tag Reading", tier: .paidUnsure),
        .init(key: "com.apple.developer.networking.networkextension", title: "Network extensions", tier: .paidUnsure),
        .init(key: "com.apple.developer.networking.vpn.api", title: "Personal VPN", tier: .paidUnsure),
        .init(key: "com.apple.developer.applesignin", title: "Sign in with Apple", tier: .paidUnsure),
        .init(key: "com.apple.developer.siri", title: "Siri", tier: .paidUnsure),
        .init(key: "com.apple.developer.usernotifications.time-sensitive", title: "Time Sensitive Notifications", tier: .paidUnsure),
        .init(key: "com.apple.developer.pass-type-identifiers", title: "Wallet", tier: .paidUnsure),
        .init(key: "com.apple.developer.weatherkit", title: "WeatherKit", tier: .paidUnsure),
    ]

    /// Every signature has these, or signing writes them itself.
    static let automatic: Set<String> = ["application-identifier", "com.apple.developer.team-identifier", "get-task-allow", "beta-reports-active", "game-center"]

    static func named(_ key: String) -> KEntitlement? { known.first { $0.key == key } }
}

/// What the person changed for one app, kept by its bundle ID.
struct KEntitlementEdits: Codable, Equatable {
    var removed: Set<String> = []
    var added: Set<String> = []
    /// The background modes the app gets, or nil to leave its own.
    var modes: [String]?

    var isEmpty: Bool { removed.isEmpty && added.isEmpty && modes == nil }
}

/// What an .ipa asks for, read from its main program.
struct KEntitlementReport: Equatable, Sendable {
    var keys: [String]
    var modes: [String]
    var extensions: Int
}

@available(iOS 26.0, *)
enum KEntitlements {
    private static let file = "sign-entitlements.json"

    static func edits(for bundleID: String) -> KEntitlementEdits {
        (KStore.load([String: KEntitlementEdits].self, from: file) ?? [:])[bundleID] ?? KEntitlementEdits()
    }

    static func save(_ edits: KEntitlementEdits, for bundleID: String) {
        var all = KStore.load([String: KEntitlementEdits].self, from: file) ?? [:]
        all[bundleID] = edits.isEmpty ? nil : edits
        KStore.save(all, to: file)
    }

    /// Whether the signed-in account is a paid one, or nil when nobody is
    /// signed in or the engine hasn't noted it. The numbers are SideSign's
    /// TeamType: 1 organization, 2 individual, 3 free.
    static func isPaid(database url: URL) -> Bool? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        guard sqlite3_open_v2(url.path, &database, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else { return nil }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(database, "SELECT ZTYPE FROM ZTEAM WHERE ZISACTIVETEAM = 1 LIMIT 1", -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW else { return nil }
        switch sqlite3_column_int(statement, 0) {
        case 1, 2: return true
        case 3: return false
        default: return nil
        }
    }

    // MARK: Reading and changing an .ipa, off the main thread

    static func read(_ ipa: URL) throws -> KEntitlementReport {
        try unpacked(ipa) { app, info, program in
            let plugIns = ["PlugIns", "Extensions"].flatMap { folder in
                (try? FileManager.default.contentsOfDirectory(atPath: app.appending(path: folder).path)) ?? []
            }
            return KEntitlementReport(keys: entitlements(of: program).keys.sorted(),
                                      modes: info["UIBackgroundModes"] as? [String] ?? [],
                                      extensions: plugIns.filter { $0.hasSuffix(".appex") }.count)
        }
    }

    /// Writes a copy of an .ipa that asks for what the person chose. The engine
    /// reads the asks from the main program's signature, so that gets a new
    /// one without a certificate. The engine signs everything after that.
    static func write(_ edits: KEntitlementEdits, from ipa: URL, to target: URL) throws {
        try unpacked(ipa) { app, info, program in
            var asks = entitlements(of: program)
            for key in edits.removed { asks[key] = nil }
            if edits.added.contains(KEntitlement.gameCenter) {
                asks[KEntitlement.gameCenter] = true
                // The name the engine goes by when it turns Game Center on for
                // the app ID. It isn't in Apple's profile, so it isn't signed.
                asks["game-center"] = true
            }
            if edits.added.contains(KEntitlement.push) { asks[KEntitlement.push] = "development" }
            var info = info
            if let modes = edits.modes { info["UIBackgroundModes"] = modes.isEmpty ? nil : modes }
            try PropertyListSerialization.data(fromPropertyList: info, format: .binary, options: 0)
                .write(to: app.appending(path: "Info.plist"), options: .atomic)
            let data = try PropertyListSerialization.data(fromPropertyList: asks, format: .xml, options: 0)
            guard LCUtils.adhocSignProgram(program.path, bundleID: info["CFBundleIdentifier"] as? String ?? "", entitlements: data),
                  Set(entitlements(of: program).keys) == Set(asks.keys) else {
                throw KSignError.engine("The entitlements couldn't be written into this app. Reset them on its Entitlements page to install it as it is.")
            }
            try PerchArchive.packApp(atPath: app.path, toIPA: target.path)
        }
    }

    static func unpacked<Result>(_ ipa: URL, _ work: (_ app: URL, _ info: [String: Any], _ program: URL) throws -> Result) throws -> Result {
        let fm = FileManager.default
        guard fm.fileExists(atPath: ipa.path) else { throw KSignError.missingFile }
        let folder = fm.temporaryDirectory.appending(path: "Entitlements-" + UUID().uuidString, directoryHint: .isDirectory)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: folder) }
        let payload = folder.appending(path: "Payload", directoryHint: .isDirectory)
        guard extract(ipa.path, folder.path, Progress(totalUnitCount: 1)) == 0,
              let name = try? fm.contentsOfDirectory(atPath: payload.path).first(where: { $0.hasSuffix(".app") }) else { throw KSignError.notIPA }
        let app = payload.appending(path: name, directoryHint: .isDirectory)
        guard let data = try? Data(contentsOf: app.appending(path: "Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let program = info["CFBundleExecutable"] as? String, !program.contains("/") else { throw KSignError.notIPA }
        return try work(app, info, app.appending(path: program, directoryHint: .notDirectory))
    }

    private static func entitlements(of program: URL) -> [String: Any] {
        guard let xml = getExecutableEntitlementXML(program.path),
              let plist = try? PropertyListSerialization.propertyList(from: Data(xml.utf8), format: nil) as? [String: Any] else { return [:] }
        return plist
    }
}

/// One .ipa's entitlements: what it asks for, what the account can have, and
/// switches for what can be changed.
@available(iOS 26.0, *)
struct KEntitlementsPage: View {
    let ipa: KIPA

    private static let modes: [(key: String, title: String, symbol: String)] = [
        ("audio", "Play audio", "speaker.wave.2"),
        ("location", "Follow your location", "location"),
        ("fetch", "Fetch new content", "arrow.down.circle"),
    ]

    @State private var report: KEntitlementReport?
    @State private var edits = KEntitlementEdits()
    @State private var paid: Bool?
    /// What the person says when no account is signed in.
    @State private var saysPaid = false
    @State private var problem: String?

    private var isPaid: Bool { paid ?? saysPaid }

    var body: some View {
        Form {
            if let report {
                account
                asks(report)
                additions(report)
                background(report)
                onlyPaid
                Section {
                    Button("Reset This App", role: .destructive) { change { $0 = KEntitlementEdits() } }.disabled(edits.isEmpty)
                } footer: {
                    Text("These choices count when you install \(ipa.name) from Kestrel Sign > Home Screen. Install it again after a change. Inside Kestrel OS, every app runs with Kestrel's own entitlements, so nothing here changes there.")
                }
            } else if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            } else {
                Section { HStack(spacing: 12) { ProgressView(); Text("Reading \(ipa.name)…") } }
            }
        }
        .navigationTitle("Entitlements")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var account: some View {
        Section {
            if let paid {
                LabeledContent("Your Apple Account", value: paid ? "Paid developer" : "Free")
            } else {
                Picker("Your Apple Account", selection: $saysPaid) {
                    Text("Free").tag(false)
                    Text("Paid developer").tag(true)
                }
            }
        } footer: {
            Text("Apple decides which entitlements an account can have. An app only gets one when it asks for it and Apple allows it. Paid means a membership in the Apple Developer Program.")
        }
    }

    private func asks(_ report: KEntitlementReport) -> some View {
        let keys = report.keys.filter { !KEntitlement.automatic.contains($0) }
        return Section {
            if keys.isEmpty { Text("Nothing special.").foregroundStyle(.secondary) }
            ForEach(keys, id: \.self) { key in
                let answer = verdict(on: key)
                if answer.canHave {
                    Toggle(isOn: Binding(get: { !edits.removed.contains(key) }, set: { on in
                        change { if on { $0.removed.remove(key) } else { $0.removed.insert(key) } }
                    })) { label(key, answer.note) }
                } else {
                    HStack {
                        label(key, answer.note)
                        Spacer(minLength: 0)
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).accessibilityLabel("Left out")
                    }
                }
            }
        } header: {
            Text("What This App Asks For")
        } footer: {
            Text("What Apple doesn't allow is left out when it's signed. The app still installs, but the parts that need it won't work, and a few apps close when something they need is missing."
                 + (report.extensions > 0 ? " Its extensions keep what they ask for, where Apple allows it." : ""))
        }
    }

    @ViewBuilder private func additions(_ report: KEntitlementReport) -> some View {
        let addable = [KEntitlement.gameCenter, KEntitlement.push].filter { !report.keys.contains($0) }
        if !addable.isEmpty {
            Section {
                ForEach(addable, id: \.self) { key in
                    Toggle(isOn: Binding(get: { isPaid && edits.added.contains(key) }, set: { on in
                        change { if on { $0.added.insert(key) } else { $0.added.remove(key) } }
                    })) { label(key, isPaid ? "The signer turns it on for this app's ID at Apple." : "Apple gives this to paid developer accounts only.") }
                    .disabled(!isPaid)
                }
            } header: {
                Text("Add")
            } footer: {
                Text("This only lets the app use the feature. An app that wasn't made for Game Center doesn't get it by asking, and the game's maker has to have set it up for this app ID.")
            }
        }
    }

    private func background(_ report: KEntitlementReport) -> some View {
        let now = edits.modes ?? report.modes
        return Section {
            ForEach(Self.modes, id: \.key) { mode in
                Toggle(isOn: Binding(get: { now.contains(mode.key) }, set: { on in
                    change {
                        let modes = on ? now + [mode.key] : now.filter { $0 != mode.key }
                        $0.modes = Set(modes) == Set(report.modes) ? nil : modes
                    }
                })) { Label(mode.title, systemImage: mode.symbol) }
            }
        } header: {
            Text("In the Background")
        } footer: {
            Text("Any account can have these. They let the app keep going when you leave it, if it was made to.")
        }
    }

    private var onlyPaid: some View {
        Section {
            DisclosureGroup("What Apple keeps for paid accounts") {
                Text(KEntitlement.known.filter { $0.tier == .paid || $0.tier == .paidUnsure }.map(\.title).formatted(.list(type: .and)))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            Text("From Apple's list of supported capabilities, as it was on December 27, 2026.")
        }
    }

    private func label(_ key: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(KEntitlement.named(key)?.title ?? key)
            Text(note).font(.caption).foregroundStyle(.secondary)
        }
    }

    /// Whether the signature can have it, and why.
    private func verdict(on key: String) -> (canHave: Bool, note: String) {
        switch KEntitlement.named(key)?.tier {
        case .everyone: (true, "Any account can have this.")
        case .unasked: (false, "Apple allows it, but the signer can't ask Apple for it.")
        case .paid: isPaid ? (true, "The signer turns it on for this app's ID at Apple.") : (false, "Apple gives this to paid developer accounts only.")
        case .paidUnsure: isPaid ? (true, "Kept if Apple's profile for this app has it. The signer may not be able to turn it on.") : (false, "Apple gives this to paid developer accounts only.")
        case nil: (false, "Not on Apple's public list, so it's left out unless Apple's profile has it.")
        }
    }

    private func change(_ edit: (inout KEntitlementEdits) -> Void) {
        edit(&edits)
        KEntitlements.save(edits, for: ipa.bundleID)
    }

    private func load() async {
        guard report == nil else { return }
        edits = KEntitlements.edits(for: ipa.bundleID)
        paid = KEntitlements.isPaid(database: KSigner.databaseFile)
        let url = ipa.url
        do {
            report = try await Task.detached(priority: .userInitiated) { try KEntitlements.read(url) }.value
        } catch {
            problem = error.localizedDescription
        }
    }
}
