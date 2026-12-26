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

@MainActor
final class KUpdater: ObservableObject {
    @AppStorage("update.repo") var repo = "nmorcka-cell/kestrel-os"
    @AppStorage("update.oneID") var oneID = true
    @Published var release: KRelease?
    @Published var status: String?
    @Published var working = false
    @Published var progress: Double?
    @Published var downloaded: URL?

    static var currentBuild: Int {
        (Bundle.main.object(forInfoDictionaryKey: "KestrelBuild") as? Int) ?? 0
    }

    private func request(_ path: String, accept: String = "application/vnd.github+json", method: String = "GET") -> URLRequest? {
        guard let token = KUpdateToken.read(), !token.isEmpty,
              let url = URL(string: path.hasPrefix("https://") ? path : "https://api.github.com/repos/\(repo)/\(path)") else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = method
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

    func check() async {
        guard let req = request("releases/latest") else { status = "Add your GitHub token first."; return }
        working = true
        defer { working = false }
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200 else { status = explain(code); return }
            let rel = try JSONDecoder().decode(KRelease.self, from: data)
            release = rel
            if Self.currentBuild > 0 && rel.build <= Self.currentBuild {
                status = "Kestrel OS is up to date."
            } else {
                status = "\(rel.name ?? rel.tag_name) is available."
            }
        } catch {
            status = "Couldn't check: \(error.localizedDescription)"
        }
    }

    func download() async {
        guard let rel = release,
              let asset = rel.assets.first(where: { $0.name == (oneID ? "KestrelOS-1AppID.ipa" : "KestrelOS.ipa") }) ?? rel.assets.first,
              let req = request(asset.url, accept: "application/octet-stream") else { return }
        working = true
        progress = 0
        defer { working = false; progress = nil }
        do {
            let (temp, response) = try await URLSession.shared.download(for: req)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200 else { status = explain(code); return }
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let folder = docs.appendingPathComponent("Kestrel/Files/Updates", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let target = folder.appendingPathComponent("\(rel.tag_name)-\(asset.name)")
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: temp, to: target)
            downloaded = target
            status = "Downloaded. Tap Install with SideStore, then pick SideStore."
        } catch {
            status = "Download failed: \(error.localizedDescription)"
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
    @StateObject private var updater = KUpdater()
    @State private var tokenText = ""
    @State private var hasToken = KUpdateToken.read() != nil

    var body: some View {
        Section {
            LabeledContent("This copy", value: KUpdater.currentBuild > 0 ? "build \(KUpdater.currentBuild)" : "Kestrel OS 4.3")
            if let rel = updater.release {
                LabeledContent("Newest", value: rel.name ?? rel.tag_name)
            }
            if let status = updater.status {
                Text(status).foregroundStyle(.secondary)
            }
            Button {
                Task { await updater.check() }
            } label: {
                HStack { Text("Check for Update"); if updater.working { Spacer(); ProgressView() } }
            }
            .disabled(!hasToken || updater.working)
            if updater.release != nil {
                Toggle("One App ID version", isOn: $updater.oneID)
                Button("Download Update") { Task { await updater.download() } }.disabled(updater.working)
            }
            if let file = updater.downloaded {
                ShareLink(item: file) { Label("Install with SideStore", systemImage: "square.and.arrow.up") }
            }
            if let notes = updater.release?.body, !notes.isEmpty {
                DisclosureGroup("What's New") { Text(notes).font(.footnote) }
            }
        } header: {
            Text("Software Update")
        } footer: {
            Text("Each week GitHub checks zContainer for new code, builds Kestrel OS with it and, only if the build works, posts a new version here. Install it with SideStore over your current copy; your apps and data stay.")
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
