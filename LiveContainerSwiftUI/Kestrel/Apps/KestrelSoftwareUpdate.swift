import SwiftUI
import Security

/// Keeps the person's GitHub token in the Keychain (never in the build).
enum KUpdateToken {
    private static let service = "kestrelos.github.token"

    static func read() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ token: String) {
        delete()
        let attrs: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
                                    kSecValueData as String: Data(token.utf8)]
        SecItemAdd(attrs as CFDictionary, nil)
    }

    static func delete() {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service] as CFDictionary)
    }
}

struct KRelease: Decodable {
    struct Asset: Decodable {
        let name: String
        let url: String
        let size: Int
    }
    let name: String?
    let tag_name: String
    let body: String?
    let published_at: String?
    let assets: [Asset]

    var build: Int { Int(tag_name.replacingOccurrences(of: "build-", with: "")) ?? 0 }
}

/// Stops at a redirect, so the address it points to can be read. GitHub
/// answers a private download with a short-lived link that needs no token.
private final class KRedirectStopper: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}

/// Finds new Kestrel OS releases on GitHub and hands them to SideStore,
/// which installs them over this copy, so apps and data stay. No app can
/// replace itself on iPadOS, so SideStore always does the last step.
@MainActor
final class KUpdater: ObservableObject {
    static let shared = KUpdater()

    @AppStorage("update.repo") var repo = "nmorcka-cell/kestrel-os"
    @AppStorage("update.auto") var automatic = true
    /// The build SideStore was last opened for, so a cancelled update
    /// doesn't open it again and again.
    @AppStorage("update.triedBuild") private var triedBuild = 0
    @AppStorage("update.lastCheck") private var lastCheck = 0.0
    @Published var release: KRelease?
    @Published var status: String?
    @Published var working = false
    @Published var downloaded: URL?
    /// Shows the "update available" question.
    @Published var offering = false
    private var offeredBuild = 0
    private var checkingOnOpen = false

    static var currentBuild: Int {
        (Bundle.main.object(forInfoDictionaryKey: "KestrelBuild") as? Int) ?? 0
    }

    /// Like "4.7", from the KESTREL_VERSION file at build time.
    static var currentVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "KestrelVersion") as? String) ?? "4"
    }

    var hasUpdate: Bool {
        guard let release else { return false }
        return release.build > Self.currentBuild
    }

    var releaseName: String { release?.name ?? release?.tag_name ?? "An update" }

    private func request(_ path: String, accept: String = "application/vnd.github+json", method: String = "GET") -> URLRequest? {
        guard let token = KUpdateToken.read(), !token.isEmpty,
              let url = URL(string: path.hasPrefix("https://") ? path : "https://api.github.com/repos/\(repo)/\(path)"),
              // The token only ever goes to GitHub's own API.
              url.scheme == "https", url.host() == "api.github.com" else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(accept, forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        return req
    }

    private func explain(_ code: Int) -> String {
        switch code {
        case 401: return "GitHub didn't accept the token. Make a new one and paste it again."
        case 403: return "The token isn't allowed to do that."
        case 404: return "GitHub couldn't find the repository with this token. Check the repository name and that the token can read it."
        default: return "GitHub answered with error \(code)."
        }
    }

    // MARK: Checking

    @discardableResult
    func check() async -> Bool {
        guard let req = request("releases/latest") else { status = "Add your GitHub token first."; return false }
        working = true
        defer { working = false }
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200 else { status = explain(code); return false }
            release = try JSONDecoder().decode(KRelease.self, from: data)
            lastCheck = Date.now.timeIntervalSince1970
            status = hasUpdate ? "\(releaseName) is available." : "Kestrel OS is up to date."
            return true
        } catch {
            status = "Couldn't check: \(error.localizedDescription)"
            return false
        }
    }

    /// Runs when Kestrel OS opens or comes back to the front: looks for a new
    /// release at most once an hour, then updates or asks.
    @available(iOS 26.0, *)
    func checkOnOpen() async {
        guard !checkingOnOpen, !working, Self.currentBuild > 0, KUpdateToken.read() != nil,
              abs(Date.now.timeIntervalSince1970 - lastCheck) > 3600 else { return }
        checkingOnOpen = true
        defer { checkingOnOpen = false }
        guard await check(), hasUpdate, let build = release?.build else { return }

        // Not over the lock screen or the start animation.
        while OSState.shared.isLocked || OSState.shared.isBooting {
            try? await Task.sleep(for: .seconds(1))
        }
        try? await Task.sleep(for: .seconds(1))
        guard UIApplication.shared.applicationState == .active else {
            lastCheck = 0
            return
        }
        if automatic && triedBuild != build {
            await install()
        } else if offeredBuild != build {
            offeredBuild = build
            offering = true
        }
    }

    // MARK: Installing

    /// The .ipa's short-lived download link, which works without the token.
    private func signedLink() async throws -> URL? {
        guard let asset = release?.assets.first(where: { $0.name.lowercased().hasSuffix(".ipa") }) else {
            fail("UPDATE-NO-FILE", "This release has no .ipa file.")
            return nil
        }
        var address = asset.url
        for _ in 0..<3 {
            guard let req = request(address, accept: "application/octet-stream") else {
                status = "Add your GitHub token first."
                return nil
            }
            let (_, response) = try await URLSession.shared.data(for: req, delegate: KRedirectStopper())
            guard let http = response as? HTTPURLResponse else { return nil }
            guard (300..<400).contains(http.statusCode), let location = http.value(forHTTPHeaderField: "Location"),
                  let target = URL(string: location), target.scheme == "https" else {
                fail("UPDATE-LINK", "\(explain(http.statusCode)) (error \(http.statusCode))")
                return nil
            }
            // GitHub's API can point to itself first, after a repository is renamed.
            if target.host() != "api.github.com" { return target }
            address = location
        }
        fail("UPDATE-LINK", "GitHub didn't give a download link.")
        return nil
    }

    /// Shows an error and tells the Troubleshooter. Checks that run by
    /// themselves don't use it.
    private func fail(_ code: String, _ text: String) {
        status = text
        KTrouble.report(.update, code: code, message: text, doing: "Updating Kestrel OS in Software Update")
    }

    /// Opens SideStore with the update. It installs over this copy.
    func install() async {
        guard let build = release?.build else { return }
        working = true
        defer { working = false }
        do {
            guard let link = try await signedLink() else { return }
            var allowed = CharacterSet.alphanumerics
            allowed.insert(charactersIn: "-._~")
            guard let encoded = link.absoluteString.addingPercentEncoding(withAllowedCharacters: allowed),
                  let url = URL(string: "sidestore://install?url=\(encoded)") else { return }
            if await UIApplication.shared.open(url) {
                triedBuild = build
                status = "SideStore has the update. Tap Install there."
            } else {
                fail("UPDATE-SIDESTORE", "SideStore didn't open. Tap Download the File, then open it with SideStore.")
            }
        } catch {
            fail("UPDATE-LINK", "Couldn't get the update: \(error.localizedDescription)")
        }
    }

    /// The way around SideStore's link: saves the .ipa to share by hand.
    func download() async {
        working = true
        defer { working = false }
        do {
            guard let link = try await signedLink() else { return }
            let (temp, response) = try await URLSession.shared.download(from: link)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200 else { fail("UPDATE-DOWNLOAD", "\(explain(code)) (error \(code))"); return }
            let folder = URL.documentsDirectory.appending(path: "Kestrel/Files/Updates", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let target = folder.appending(path: "KestrelOs-\(release?.tag_name ?? "update").ipa")
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: temp, to: target)
            downloaded = target
            status = "Downloaded. Tap Open with SideStore, then pick SideStore."
        } catch {
            fail("UPDATE-DOWNLOAD", "Download failed: \(error.localizedDescription)")
        }
    }

    func startBuild() async {
        guard var req = request("actions/workflows/auto-update.yml/dispatches", method: "POST") else { status = "Add your GitHub token first."; return }
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["ref": "main"])
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        working = true
        defer { working = false }
        do {
            let (_, response) = try await URLSession.shared.data(for: req)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if code == 204 {
                status = "Update build started. Check again in about 10 minutes."
            } else if code == 403 || code == 404 {
                status = "This token can only read. To start builds from here, give the token Actions: Read and write."
            } else {
                status = explain(code)
            }
        } catch {
            status = "Couldn't start the build: \(error.localizedDescription)"
        }
    }
}

/// Settings > Software Update.
@available(iOS 26.0, *)
struct KSoftwareUpdatePage: View {
    @ObservedObject private var updater = KUpdater.shared
    @State private var tokenText = ""
    @State private var hasToken = KUpdateToken.read() != nil

    var body: some View {
        Section {
            LabeledContent("This copy", value: "\(KUpdater.currentVersion) (build \(KUpdater.currentBuild))")
            if let rel = updater.release {
                LabeledContent("Newest", value: rel.name ?? rel.tag_name)
            }
            if let status = updater.status {
                Text(status).foregroundStyle(.secondary)
            }
            if updater.hasUpdate {
                Button("Update Now") { Task { await updater.install() } }
                    .bold()
                    .disabled(updater.working)
            }
            Button {
                Task { await updater.check() }
            } label: {
                HStack { Text("Check for Update"); if updater.working { Spacer(); ProgressView() } }
            }
            .disabled(!hasToken || updater.working)
            Toggle("Update Automatically", isOn: $updater.automatic)
            if updater.hasUpdate {
                Button("Download the File") { Task { await updater.download() } }.disabled(updater.working)
            }
            if let file = updater.downloaded {
                ShareLink(item: file) { Label("Open with SideStore", systemImage: "square.and.arrow.up") }
            }
            if let notes = updater.release?.body, !notes.isEmpty {
                DisclosureGroup("What's New") { Text(notes).font(.footnote) }
            }
        } header: {
            Text("Software Update")
        } footer: {
            Text("Kestrel OS looks for a new version on GitHub when you open it, at most once an hour. With Update Automatically on, it opens SideStore with the update, and you tap Install there. iPadOS doesn't let an app replace itself. The update goes over this copy, so your apps and data stay. Use the SideStore and Apple Account that installed Kestrel OS, with LocalDevVPN on, and don't delete the app first.")
        }

        Section {
            if hasToken {
                Label("Token saved in the Keychain", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                Button("Start an Update Build Now") { Task { await updater.startBuild() } }.disabled(updater.working)
                Button("Remove Token", role: .destructive) { KUpdateToken.delete(); hasToken = false }
            } else {
                SecureField("Paste your GitHub token", text: $tokenText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Save Token") {
                    let trimmed = tokenText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    KUpdateToken.save(trimmed)
                    tokenText = ""
                    hasToken = true
                    Task { await updater.check() }
                }
            }
            TextField("Repository", text: $updater.repo)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        } header: {
            Text("GitHub Access")
        } footer: {
            Text("Your repository is private, so Kestrel needs a token that can read it. On github.com go to Settings > Developer settings > Personal access tokens > Fine-grained tokens > Generate new token. Under Repository access pick Only select repositories and choose kestrel-os. Under Permissions set Contents to Read-only. To start builds from here as well, also set Actions to Read and write. The token stays in this iPad's Keychain and is never put in the app.")
        }
    }
}
