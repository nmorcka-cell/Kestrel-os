//
//  PerchStore.swift
//  Kestrel OS — Perch tweak store
//
//  Keeps the repo list, downloads package indexes and .deb files, and puts
//  tweak libraries where LiveContainer's TweakLoader loads them:
//  the root of the Tweaks folder for every app, or an app's own tweak folder.
//

import SwiftUI
import UIKit

/// A failure with a message for the person using Perch.
struct PerchError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// One tweak library found in a downloaded package.
struct PerchStagedTweak: Identifiable, Hashable {
    let name: String
    let fileURL: URL
    let filterURL: URL?
    let bundles: [String]
    let executables: [String]
    /// Only hooks SpringBoard, system daemons or Apple's own apps.
    let systemOnly: Bool
    /// Can't load in Kestrel's apps at all (for example, no arm64 code).
    let unusable: Bool
    let notes: [String]

    var id: String { name }
}

/// An app bundle found in a downloaded package (a jailbreak app).
struct PerchStagedApp: Identifiable, Hashable {
    let name: String
    let bundleID: String
    let bundleURL: URL

    var id: String { bundleURL.path }
}

/// A package downloaded and unpacked, waiting for the person to pick apps.
struct PerchStaged: Identifiable {
    let id = UUID()
    let package: PerchPackage
    let folder: URL
    let tweaks: [PerchStagedTweak]
    let apps: [PerchStagedApp]
    let notes: [String]

    var usableTweaks: [PerchStagedTweak] { tweaks.filter { !$0.unusable } }
    var systemOnly: Bool { !tweaks.isEmpty && tweaks.allSatisfy(\.systemOnly) }
    var canInstall: Bool { !usableTweaks.isEmpty && !systemOnly }

    /// Bundle IDs the tweak's filters name, to tick those apps first.
    var filterBundleIDs: Set<String> {
        Set(tweaks.flatMap(\.bundles).map { $0.lowercased() })
    }
}

@available(iOS 26.0, *)
enum PerchTab: Hashable {
    case browse, sources, installed, terminal, local
}

@available(iOS 26.0, *)
@MainActor
final class PerchStore: ObservableObject {
    static let shared = PerchStore()

    /// Well-known tweak stores, offered as one-tap adds. None is added until the person taps it.
    static let suggested: [(name: String, url: String, about: String)] = [
        ("Chariz", "https://repo.chariz.com/", "A long-running tweak store with free and paid tweaks."),
        ("Havoc", "https://havoc.app/", "A tweak marketplace with free and paid tweaks."),
    ]

    @Published var tab: PerchTab = .browse
    @Published private(set) var repos: [PerchRepo] = []
    @Published private(set) var packagesByRepo: [String: [PerchPackage]] = [:]
    @Published private(set) var sortedPackages: [PerchPackage] = []
    @Published private(set) var sections: [String] = []
    @Published private(set) var installs: [PerchInstall] = []
    @Published private(set) var refreshing: Set<String> = []
    /// The package being downloaded, if any.
    @Published private(set) var working: String?

    private var loaded = false

    private var baseFolder: URL {
        LCPath.docPath.appendingPathComponent("Kestrel/Perch", isDirectory: true)
    }
    private var cacheFolder: URL { baseFolder.appendingPathComponent("Cache", isDirectory: true) }
    private var reposFile: URL { baseFolder.appendingPathComponent("repos.json") }
    private var installsFile: URL { baseFolder.appendingPathComponent("installs.json") }

    // MARK: Loading and saving

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        try? FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
        repos = Self.read([PerchRepo].self, from: reposFile) ?? []
        installs = Self.read([PerchInstall].self, from: installsFile) ?? []
        let repoList = repos
        let cache = cacheFolder
        Task {
            let cached = await Task.detached(priority: .userInitiated) { () -> [String: [PerchPackage]] in
                var result: [String: [PerchPackage]] = [:]
                for repo in repoList {
                    let file = cache.appendingPathComponent(PerchStore.cacheName(repo.url))
                    if let list = PerchStore.read([PerchPackage].self, from: file) {
                        result[repo.url] = list
                    }
                }
                return result
            }.value
            for (url, list) in cached where packagesByRepo[url] == nil {
                packagesByRepo[url] = list
            }
            rebuildIndex()
        }
    }

    nonisolated static func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(type, from: data)
    }

    nonisolated static func write<T: Encodable>(_ value: T, to url: URL) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(value) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    nonisolated static func cacheName(_ url: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in url.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(format: "%016llx.json", hash)
    }

    private func saveRepos() { Self.write(repos, to: reposFile) }
    private func saveInstalls() { Self.write(installs, to: installsFile) }

    private func rebuildIndex() {
        let all = repos.flatMap { packagesByRepo[$0.url] ?? [] }
        sortedPackages = all.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        var counts: [String: Int] = [:]
        for package in all {
            if let section = package.section, !section.isEmpty { counts[section, default: 0] += 1 }
        }
        sections = counts.sorted { $0.value > $1.value }.prefix(14).map(\.key)
    }

    // MARK: Repos

    func repoName(for url: String) -> String {
        repos.first(where: { $0.url == url })?.displayName ?? (URL(string: url)?.host ?? url)
    }

    /// Adds a repo and loads its packages. Returns a message when the address can't be used.
    func addRepo(_ typed: String) async -> String? {
        guard let url = PerchRepo.normalize(typed) else {
            return "That doesn't look like a repo address. Try something like https://repo.example.com"
        }
        if repos.contains(where: { $0.url.lowercased() == url.lowercased() }) {
            return "That source is already in your list."
        }
        repos.append(PerchRepo(url: url))
        saveRepos()
        await refresh(url)
        if let repo = repos.first(where: { $0.url == url }), let error = repo.lastError, repo.packageCount == 0 {
            return "Added, but its packages didn't load: \(error)"
        }
        return nil
    }

    func removeRepo(_ url: String) {
        repos.removeAll { $0.url == url }
        packagesByRepo[url] = nil
        try? FileManager.default.removeItem(at: cacheFolder.appendingPathComponent(Self.cacheName(url)))
        saveRepos()
        rebuildIndex()
    }

    func refreshAll() async {
        await withTaskGroup(of: Void.self) { group in
            for repo in repos {
                let url = repo.url
                group.addTask { await self.refresh(url) }
            }
        }
    }

    func refresh(_ url: String) async {
        guard !refreshing.contains(url) else { return }
        refreshing.insert(url)
        defer { refreshing.remove(url) }
        let cacheFile = cacheFolder.appendingPathComponent(Self.cacheName(url))
        do {
            let result = try await Task.detached(priority: .userInitiated) {
                let fetched = try await PerchFetcher.fetchRepo(base: url)
                PerchStore.write(fetched.packages, to: cacheFile)
                return fetched
            }.value
            guard let index = repos.firstIndex(where: { $0.url == url }) else { return }
            let info = result.info
            repos[index].name = info["label"] ?? info["origin"] ?? repos[index].name
            repos[index].details = info["description"] ?? repos[index].details
            repos[index].lastRefreshed = Date()
            repos[index].packageCount = result.packages.count
            repos[index].lastError = nil
            packagesByRepo[url] = result.packages
        } catch {
            if let index = repos.firstIndex(where: { $0.url == url }) {
                repos[index].lastError = error.localizedDescription
                // Sources refresh by themselves, so being offline isn't news.
                if !KProblemGuide.isOffline(error.localizedDescription) {
                    KTrouble.report(.tweak, code: "TWEAK-SOURCE", message: error.localizedDescription, doing: "Refreshing \(repos[index].displayName) in Perch")
                }
            }
        }
        saveRepos()
        rebuildIndex()
    }

    // MARK: Browsing

    func search(_ query: String, section: String?) -> [PerchPackage] {
        var list = sortedPackages
        if let section { list = list.filter { $0.section == section } }
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return list }
        return list.filter {
            $0.name.localizedCaseInsensitiveContains(q)
                || $0.identifier.localizedCaseInsensitiveContains(q)
                || $0.summary.localizedCaseInsensitiveContains(q)
                || ($0.author ?? "").localizedCaseInsensitiveContains(q)
        }
    }

    func installs(for packageID: String) -> [PerchInstall] {
        installs.filter { $0.packageID == packageID }
    }

    /// The newest version of an installed package in its repo, when it's newer than what's installed.
    func update(for install: PerchInstall) -> PerchPackage? {
        guard let latest = packagesByRepo[install.repoURL]?.first(where: { $0.identifier == install.packageID }),
              DebVersion.compare(latest.version, install.version) > 0 else { return nil }
        return latest
    }

    var updateCount: Int {
        Set(installs.filter { update(for: $0) != nil }.map(\.packageID)).count
    }

    func package(for install: PerchInstall) -> PerchPackage? {
        packagesByRepo[install.repoURL]?.first(where: { $0.identifier == install.packageID })
    }

    // MARK: Apps that can take tweaks

    var guestApps: [LCAppModel] {
        DataManager.shared.model.apps.sorted {
            ($0.appInfo.displayName() ?? "").localizedCaseInsensitiveCompare($1.appInfo.displayName() ?? "") == .orderedAscending
        }
    }

    // MARK: Downloading

    /// Downloads and unpacks a package, and finds the tweak libraries in it.
    func prepare(_ package: PerchPackage) async throws -> PerchStaged {
        guard !package.isPaid else {
            throw PerchError("This is a paid tweak. Perch can't buy tweaks, so it can't install this one.")
        }
        guard working == nil else { throw PerchError("Perch is already downloading another tweak.") }
        guard let url = package.downloadURL else { throw PerchError("The repo lists no download for this tweak.") }
        working = package.id
        defer { working = nil }
        let staging = FileManager.default.temporaryDirectory
            .appendingPathComponent("Perch", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            return try await Task.detached(priority: .userInitiated) {
                try await PerchFetcher.downloadAndInspect(package: package, from: url, staging: staging)
            }.value
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw error
        }
    }

    /// Prepares a .deb or .dylib picked in Files, for the same install
    /// sheet as a repo tweak.
    func prepareLocal(_ picked: URL) async throws -> PerchStaged {
        guard working == nil else { throw PerchError("Perch is already working on another tweak.") }
        let ext = picked.pathExtension.lowercased()
        guard ext == "deb" || ext == "dylib" else {
            throw PerchError("Pick a .deb or a .dylib file.")
        }
        working = "local"
        defer { working = nil }
        let fm = FileManager.default
        let staging = fm.temporaryDirectory
            .appendingPathComponent("Perch", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        let scoped = picked.startAccessingSecurityScopedResource()
        defer { if scoped { picked.stopAccessingSecurityScopedResource() } }
        let name = picked.deletingPathExtension().lastPathComponent
        let stanza: [String: String] = [
            "package": "local." + Self.safeName(name).lowercased(),
            "name": name,
            "version": "local",
            "filename": picked.lastPathComponent,
            "description": "Installed from Files",
            "section": "Tweaks"
        ]
        guard let package = PerchPackage(stanza: stanza, repoURL: "file://local", downloadBase: "file://local") else {
            throw CocoaError(.fileReadCorruptFile)
        }
        do {
            if ext == "deb" {
                let deb = staging.appendingPathComponent("package.deb")
                try fm.copyItem(at: picked, to: deb)
                return try await Task.detached(priority: .userInitiated) {
                    try PerchFetcher.inspectDeb(deb, package: package, staging: staging)
                }.value
            }
            let folder = staging.appendingPathComponent("root/Library/MobileSubstrate/DynamicLibraries", isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let dylib = folder.appendingPathComponent(picked.lastPathComponent)
            try fm.copyItem(at: picked, to: dylib)
            return try await Task.detached(priority: .userInitiated) {
                PerchStaged(package: package, folder: staging, tweaks: [PerchFetcher.inspectLocalTweak(dylib)], apps: [], notes: [])
            }.value
        } catch {
            try? fm.removeItem(at: staging)
            throw error
        }
    }

    /// Adds an app from a package to Kestrel through zContainer's installer,
    /// the same way an imported .ipa is added.
    func addApp(_ app: PerchStagedApp) async throws {
        guard let installer = KestrelBridge.shared.installIPAs else {
            throw PerchError("Open the Apps icon once so its installer is ready, then try again.")
        }
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("PerchApps", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let ipa = folder.appendingPathComponent(Self.safeName(app.name) + ".ipa")
        let source = app.bundleURL
        try await Task.detached(priority: .userInitiated) {
            try PerchArchive.packApp(atPath: source.path, toIPA: ipa.path)
        }.value
        installer([ipa])
        KestrelBridge.shared.openContainer()
    }

    func discard(_ staged: PerchStaged) {
        try? FileManager.default.removeItem(at: staged.folder)
    }

    // MARK: Installing

    nonisolated static func safeName(_ text: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-_ "))
        let cleaned = String(text.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" })
            .trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? "Tweak" : cleaned
    }

    private func newTweakFolderName(for appName: String) -> String {
        let fm = FileManager.default
        let base = Self.safeName(appName) + " Tweaks"
        var name = base
        var n = 2
        while fm.fileExists(atPath: LCPath.tweakPath.appendingPathComponent(name).path)
                || fm.fileExists(atPath: LCPath.tweakPath.appendingPathComponent(name + ".disabled").path) {
            name = "\(base) \(n)"
            n += 1
        }
        return name
    }

    /// Copies the tweak's libraries into place. Returns notes worth showing, such as apps that were skipped.
    @discardableResult
    func install(_ staged: PerchStaged, allApps: Bool, apps: [LCAppModel]) async throws -> [String] {
        guard staged.canInstall else {
            throw PerchError(staged.systemOnly
                ? "This tweak only changes SpringBoard or the system, which Kestrel can't change."
                : "This package has no tweak that apps in Kestrel can load.")
        }
        let fm = FileManager.default
        let root = LCPath.tweakPath
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let package = staged.package
        let safeID = Self.safeName(package.identifier)
        var notes: [String] = []
        var foldersToSign: [URL] = []

        func record(_ target: PerchTarget, items: [String]) {
            let old = installs.first { $0.packageID == package.identifier && $0.target == target }
            for item in old?.items ?? [] where !items.contains(item) {
                try? fm.removeItem(at: root.appendingPathComponent(item))
            }
            installs.removeAll { $0.packageID == package.identifier && $0.target == target }
            installs.append(PerchInstall(
                packageID: package.identifier, name: package.name, version: package.version,
                repoURL: package.repoURL, iconURL: package.icon, target: target, items: items,
                installedAt: Date(), notes: staged.notes + staged.usableTweaks.flatMap(\.notes)))
        }

        if allApps {
            var items: [String] = []
            for tweak in staged.usableTweaks {
                let name = "Perch-\(safeID)-\(tweak.name)"
                let dest = root.appendingPathComponent(name)
                try? fm.removeItem(at: dest)
                try fm.copyItem(at: tweak.fileURL, to: dest)
                items.append(name)
            }
            record(.allApps, items: items)
            foldersToSign.append(root)
        }

        for app in apps {
            let appName = app.appInfo.displayName() ?? "App"
            let bundleID = app.appInfo.bundleIdentifier() ?? appName
            if app.appInfo.isShared {
                notes.append("\(appName) is a shared app, so it can't take tweaks. Make it private in its settings, then try again.")
                continue
            }
            var folder = (app.uiTweakFolder ?? "").trimmingCharacters(in: .whitespaces)
            if folder.isEmpty {
                folder = newTweakFolderName(for: appName)
                try fm.createDirectory(at: root.appendingPathComponent(folder), withIntermediateDirectories: true)
                if !DataManager.shared.model.tweakFolderNames.contains(folder) {
                    DataManager.shared.model.tweakFolderNames.append(folder)
                }
                app.uiTweakFolder = folder
            } else {
                try fm.createDirectory(at: root.appendingPathComponent(folder), withIntermediateDirectories: true)
            }
            let packFolder = root.appendingPathComponent(folder).appendingPathComponent("Perch-\(safeID)", isDirectory: true)
            try? fm.removeItem(at: packFolder)
            try fm.createDirectory(at: packFolder, withIntermediateDirectories: true)
            for tweak in staged.usableTweaks {
                try fm.copyItem(at: tweak.fileURL, to: packFolder.appendingPathComponent(tweak.name))
                if let filter = tweak.filterURL {
                    try? fm.copyItem(at: filter, to: packFolder.appendingPathComponent(filter.lastPathComponent))
                }
            }
            record(.app(bundleID: bundleID, name: appName, folder: folder), items: ["\(folder)/Perch-\(safeID)"])
            foldersToSign.append(packFolder)
        }
        saveInstalls()

        // LiveContainer signs tweaks again before an app opens; signing now just saves time then.
        if LCUtils.tweakAutoSignEnabled && LCUtils.hasSigningCertificate {
            for folder in foldersToSign {
                do {
                    _ = try await LCUtils.signTweaks(tweakFolderUrl: folder, force: false, recursive: folder != root,
                                                     includeDisabled: false, disableOnFailure: false)
                } catch {
                    notes.append("Signing didn't finish yet (\(error.localizedDescription)). It's tried again when the app opens.")
                }
            }
        }
        return notes
    }

    /// Takes a package out of one app, or out of "All apps".
    func uninstall(_ install: PerchInstall) {
        let fm = FileManager.default
        for item in install.items where !item.isEmpty && !item.contains("..") {
            try? fm.removeItem(at: LCPath.tweakPath.appendingPathComponent(item))
        }
        installs.removeAll { $0.id == install.id }
        saveInstalls()
    }

    /// Installs the newest version for every app that has this package.
    func updateEverywhere(_ packageID: String) async throws -> [String] {
        let current = installs(for: packageID)
        guard let first = current.first, let latest = update(for: first) ?? package(for: first) else {
            throw PerchError("This tweak isn't in your sources any more, so there's nothing to update from.")
        }
        let staged = try await prepare(latest)
        defer { discard(staged) }
        let allApps = current.contains { $0.target == .allApps }
        let bundleIDs = Set(current.compactMap { install -> String? in
            if case .app(let id, _, _) = install.target { return id }
            return nil
        })
        let apps = guestApps.filter { bundleIDs.contains($0.appInfo.bundleIdentifier() ?? "") }
        return try await install(staged, allApps: allApps, apps: apps)
    }
}

// MARK: - Network and package work (off the main thread)

enum PerchFetcher {
    static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 600
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = ["User-Agent": "Perch/1.0 (Kestrel OS)"]
        return URLSession(configuration: config)
    }()

    static func get(_ url: URL) async -> Data? {
        guard let (data, response) = try? await session.data(from: url),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              !data.isEmpty else { return nil }
        return data
    }

    static func fetchRepo(base: String) async throws -> (info: [String: String], packages: [PerchPackage]) {
        guard URL(string: base) != nil else { throw PerchError("That address isn't valid.") }
        var info: [String: String] = [:]
        if let url = URL(string: base + "Release"), let data = await get(url) {
            info = ControlParser.first(String(decoding: data, as: UTF8.self))
        }
        let names = ["Packages.xz", "Packages.gz", "Packages.bz2", "Packages.zst", "Packages.lzma", "Packages"]
        var downloadBase = base
        if let range = base.range(of: "/dists/") {
            downloadBase = String(base[..<range.lowerBound]) + "/"
        }
        var places: [(prefix: String, downloadBase: String)] = [(base, downloadBase)]
        if !base.contains("/dists/") {
            for arch in ["iphoneos-arm64", "iphoneos-arm"] {
                places.append((base + "dists/stable/main/binary-\(arch)/", base))
            }
        }
        var lastProblem: String?
        for place in places {
            for name in names {
                guard let url = URL(string: place.prefix + name), let data = await get(url) else { continue }
                var raw = data
                if name != "Packages" {
                    do {
                        raw = try PerchArchive.decompressData(data)
                    } catch {
                        lastProblem = error.localizedDescription
                        continue
                    }
                }
                let text = String(decoding: raw, as: UTF8.self)
                guard text.range(of: "Package:", options: .caseInsensitive) != nil else { continue }
                let packages = ControlParser.stanzas(text).compactMap {
                    PerchPackage(stanza: $0, repoURL: base, downloadBase: place.downloadBase)
                }
                return (info, newest(packages))
            }
        }
        throw PerchError(lastProblem ?? "Couldn't find a package list at this address. Check that it's a Cydia or Sileo repo.")
    }

    /// One entry per package: the newest version, rootless when there's a tie.
    private static func newest(_ packages: [PerchPackage]) -> [PerchPackage] {
        var best: [String: PerchPackage] = [:]
        for package in packages {
            if let existing = best[package.identifier] {
                let order = DebVersion.compare(package.version, existing.version)
                if order < 0 || (order == 0 && !(package.isRootless && !existing.isRootless)) { continue }
            }
            best[package.identifier] = package
        }
        return Array(best.values)
    }

    // MARK: Tweak inspection

    private static let tweakFolders = [
        "Library/MobileSubstrate/DynamicLibraries/",
        "Library/TweakInject/",
        "usr/lib/TweakInject/",
    ]

    /// Framework bundle IDs that mean "any app that uses this framework".
    private static let frameworkBundles: Set<String> = [
        "com.apple.uikit", "com.apple.foundation", "com.apple.corefoundation", "com.apple.webkit",
        "com.apple.avfoundation", "com.apple.avkit", "com.apple.mediaplayer", "com.apple.quartzcore",
        "com.apple.coregraphics", "com.apple.security", "com.apple.storekit", "com.apple.safariservices",
        "com.apple.gamekit", "com.apple.coretext", "com.apple.corelocation", "com.apple.mapkit",
        "com.apple.metal", "com.apple.photos", "com.apple.imageio", "com.apple.javascriptcore",
        "com.apple.audiotoolbox", "com.apple.coremedia", "com.apple.systemconfiguration",
        "com.apple.cfnetwork", "com.apple.network", "com.apple.usernotifications",
        "com.apple.localauthentication", "com.apple.coredata", "com.apple.coreimage",
        "com.apple.coremotion", "com.apple.authenticationservices", "com.apple.messageui",
        "com.apple.contacts", "com.apple.contactsui", "com.apple.corebluetooth",
        "com.apple.coretelephony", "com.apple.gamecontroller", "com.apple.spritekit",
        "com.apple.scenekit", "com.apple.arkit", "com.apple.swiftui", "com.apple.photosui",
    ]

    /// System libraries in /usr/lib that every iPad has.
    private static let systemLibraryPrefixes = [
        "libSystem", "libobjc", "libc++", "libz", "libsqlite3", "libxml2", "libbz2", "libcompression",
        "libiconv", "libresolv", "libMobileGestalt", "libswift", "libicucore", "liblzma", "libnetwork",
        "libbsm", "libarchive", "libcharset", "libcache", "libapple_nghttp2", "libmis",
        "libxslt", "libexslt", "libpcap", "libutil", "libncurses", "libedit", "libffi", "libstdc++",
    ]

    private static func displayName(_ dependency: String) -> String {
        let last = (dependency as NSString).lastPathComponent
        if dependency.contains(".framework/") {
            return last + " framework"
        }
        return last
    }

    private static func missingLibrary(_ dependency: String) -> Bool {
        if dependency == "@rpath/CydiaSubstrate.framework/CydiaSubstrate" { return false }
        if dependency.hasPrefix("/System/") { return false }
        if dependency.hasPrefix("@rpath/libswift") { return false }
        if dependency.hasPrefix("/usr/lib/") {
            let name = (dependency as NSString).lastPathComponent
            return !systemLibraryPrefixes.contains { name.hasPrefix($0) }
        }
        return true
    }

    static func downloadAndInspect(package: PerchPackage, from url: URL, staging: URL) async throws -> PerchStaged {
        let fm = FileManager.default
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        let (temp, response) = try await session.download(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            try? fm.removeItem(at: temp)
            if http.statusCode == 401 || http.statusCode == 403 {
                throw PerchError("The repo wouldn't hand over this tweak (error \(http.statusCode)). It may need an account or a purchase.")
            }
            throw PerchError("The download failed (error \(http.statusCode)).")
        }
        let deb = staging.appendingPathComponent("package.deb")
        try? fm.removeItem(at: deb)
        try fm.moveItem(at: temp, to: deb)
        return try inspectDeb(deb, package: package, staging: staging)
    }

    /// Unpacks a .deb already in the staging folder and finds the app
    /// tweaks and apps in it. Used for repo downloads and for .deb files
    /// picked in Files.
    static func inspectDeb(_ deb: URL, package: PerchPackage, staging: URL) throws -> PerchStaged {
        let fm = FileManager.default
        let root = staging.appendingPathComponent("root", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        _ = try PerchArchive.unpackDeb(atPath: deb.path, toFolder: root.path)
        try? fm.removeItem(at: deb)

        var tweaks: [PerchStagedTweak] = []
        let rootPath = root.standardizedFileURL.path
        var otherFiles = 0
        var hasPrefs = false
        if let walker = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey]) {
            for case let file as URL in walker {
                guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
                var relative = String(file.standardizedFileURL.path.dropFirst(rootPath.count))
                while relative.hasPrefix("/") { relative.removeFirst() }
                for jb in ["private/var/jb/", "var/jb/"] where relative.hasPrefix(jb) {
                    relative.removeFirst(jb.count)
                }
                if relative.hasPrefix("Library/PreferenceBundles/") || relative.hasPrefix("Library/PreferenceLoader/") {
                    hasPrefs = true
                }
                guard relative.hasSuffix(".dylib"),
                      let folder = tweakFolders.first(where: { relative.hasPrefix($0) }),
                      !relative.dropFirst(folder.count).contains("/") else {
                    otherFiles += 1
                    continue
                }
                tweaks.append(inspectTweak(file))
            }
        }

        let apps = findApps(in: root)
        var notes: [String] = []
        if tweaks.isEmpty && apps.isEmpty {
            throw PerchError("This package has no app or app tweak in it. It may be a theme, a command-line tool, a library, or a system add-on, which Kestrel can't use.")
        }
        if !apps.isEmpty {
            notes.append("Apps made for jailbreaks often need root access or system files. They're added like any other app, but some may not open or may only partly work.")
        }
        if hasPrefs {
            notes.append("Its settings pane is for the jailbreak Settings app, so it won't show up. The tweak runs with its default settings.")
        }
        let skipDepends = ["mobilesubstrate", "firmware", "cy+", "com.ex.substitute", "org.coolstar.libhooker",
                           "ellekit", "libhooker", "libsubstrate", "com.saurik.substrate", "preferenceloader", "coreutils",
                           "rocketbootstrap", "com.rpetrich.rocketbootstrap", "libroot", "com.opa334.libroot"]
        let depends = (package.depends ?? "")
            .split(whereSeparator: { $0 == "," || $0 == "|" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .compactMap { $0.split(separator: " ").first.map(String.init) }
            .filter { dep in !skipDepends.contains { dep.lowercased().hasPrefix($0) } }
        if !depends.isEmpty {
            notes.append("The repo says it also needs \(depends.joined(separator: ", ")). Perch doesn't install those, so parts of it may not work.")
        }
        return PerchStaged(package: package, folder: staging, tweaks: tweaks, apps: apps, notes: notes)
    }

    /// App bundles in a package's Applications folder, rootful or rootless.
    private static func findApps(in root: URL) -> [PerchStagedApp] {
        let fm = FileManager.default
        var apps: [PerchStagedApp] = []
        for base in ["Applications", "var/jb/Applications", "private/var/jb/Applications"] {
            let folder = root.appendingPathComponent(base, isDirectory: true)
            guard let names = try? fm.contentsOfDirectory(atPath: folder.path) else { continue }
            for name in names.sorted() where name.lowercased().hasSuffix(".app") {
                let bundle = folder.appendingPathComponent(name, isDirectory: true)
                let infoURL = bundle.appendingPathComponent("Info.plist")
                guard let data = try? Data(contentsOf: infoURL),
                      let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                      let executable = info["CFBundleExecutable"] as? String,
                      fm.fileExists(atPath: bundle.appendingPathComponent(executable).path) else { continue }
                let display = (info["CFBundleDisplayName"] as? String) ?? (info["CFBundleName"] as? String)
                    ?? String(name.dropLast(4))
                let bundleID = (info["CFBundleIdentifier"] as? String) ?? display
                apps.append(PerchStagedApp(name: display, bundleID: bundleID, bundleURL: bundle))
            }
        }
        return apps
    }

    /// Looks at a .dylib picked in Files the way a repo tweak is looked at.
    static func inspectLocalTweak(_ file: URL) -> PerchStagedTweak {
        inspectTweak(file)
    }

    private static func inspectTweak(_ file: URL) -> PerchStagedTweak {
        let name = file.lastPathComponent
        let filter = file.deletingPathExtension().appendingPathExtension("plist")
        var bundles: [String] = []
        var executables: [String] = []
        var filterURL: URL?
        if FileManager.default.fileExists(atPath: filter.path) {
            filterURL = filter
            if let data = try? Data(contentsOf: filter),
               let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
               let filterDict = plist["Filter"] as? [String: Any] {
                bundles = filterDict["Bundles"] as? [String] ?? []
                executables = filterDict["Executables"] as? [String] ?? []
            }
        }
        // "Only system targets": every filter entry names SpringBoard, a daemon or one of Apple's own apps.
        let appleOnly = bundles.allSatisfy {
            let id = $0.lowercased()
            return id.hasPrefix("com.apple.") && !frameworkBundles.contains(id)
        }
        let systemOnly = (!bundles.isEmpty || !executables.isEmpty) && appleOnly

        var notes: [String] = []
        var unusable = false
        do {
            let info = try PerchArchive.prepareMachO(atPath: file.path)
            let isMachO = info["isMachO"] as? Bool ?? false
            let arm64 = info["arm64"] as? Bool ?? false
            let arm64e = info["arm64e"] as? Bool ?? false
            let deps = info["dependencies"] as? [String] ?? []
            if !isMachO {
                unusable = true
                notes.append("\(name) isn't a library this iPad can load.")
            } else if !arm64 {
                unusable = true
                notes.append(arm64e
                    ? "\(name) is built only for arm64e, which apps in Kestrel can't load."
                    : "\(name) has no arm64 code, so it can't load.")
            }
            let missing = deps.filter(missingLibrary).map(displayName)
            if !missing.isEmpty {
                notes.append("\(name) needs \(missing.joined(separator: ", ")) from a jailbreak, which Kestrel doesn't have, so it won't load. If the library is a tweak package of its own, install that one for the same app first; most need a real jailbreak.")
            }
        } catch {
            unusable = true
            notes.append("\(name): \(error.localizedDescription)")
        }
        if systemOnly {
            notes.append("\(name) only changes SpringBoard, system services or Apple's own apps, which Kestrel can't change.")
        }
        return PerchStagedTweak(name: name, fileURL: file, filterURL: filterURL, bundles: bundles,
                                executables: executables, systemOnly: systemOnly, unusable: unusable, notes: notes)
    }
}
