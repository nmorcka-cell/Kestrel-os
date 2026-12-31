// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers

/// Only the provisioning profile of the running app can confirm renewal.
/// Never treat the signer's own database entry as Kestrel's expiration date.
@available(iOS 26.0, *)
struct KRenewalSection: View {
    @ObservedObject private var signer = KSigner.shared
    @State private var picking = false
    @State private var confirming = false
    @State private var preparing = false
    @State private var errorMessage: String?
    @AppStorage("Kestrel.LastRenewal.v1") private var receipt = Data()
    private var profile: KProvisioningProfile? { KProfileStore.shared.kestrels }

    private struct Receipt: Codable {
        let expires: Date
        let team: String
        let identifier: String
    }

    private var current: Receipt? {
        guard let p = profile, let end = p.expires, let id = p.appID, !p.teamID.isEmpty,
              let bundle = Bundle.main.bundleIdentifier, id == p.teamID + "." + bundle,
              bundle == KV2Rules.host || bundle == KV2Rules.host + "." + p.teamID else { return nil }
        return Receipt(expires: end, team: p.teamID, identifier: id)
    }

    private var ready: Bool {
        current != nil && signer.isSignedIn && signer.pairing != .none && !signer.isBusy && !preparing
    }

    var body: some View {
        Section {
            if let p = profile, let end = p.expires {
                HStack(spacing: 14) {
                    KExpiryRing(starts: p.created, expires: end, size: 52)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Installed profile").font(.headline)
                        Text("Expires \(end.formatted(date: .abbreviated, time: .shortened))")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            if let prior = try? JSONDecoder().decode(Receipt.self, from: receipt) {
                let ok = KV2Rules.renewed(previous: prior.expires, current: profile?.expires,
                    previousTeam: prior.team, currentTeam: profile?.teamID ?? "",
                    previousID: prior.identifier, currentID: profile?.appID ?? "")
                Label(ok ? "Renewed · iPadOS has a later expiry" : "Refresh unconfirmed. If the expiry stays the same, use the app that installed Kestrel.",
                      systemImage: ok ? "checkmark.seal.fill" : "clock.badge.questionmark")
                    .foregroundStyle(ok ? Color.green : Color.orange).font(.subheadline)
                Button("Dismiss Status") { receipt = Data() }.font(.caption).buttonStyle(.borderless)
            }
            Button { confirming = true } label: {
                HStack {
                    if preparing { ProgressView() }
                    Label(preparing ? "Checking the IPA…" : "Refresh Kestrel OS", systemImage: "arrow.clockwise")
                }.frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent).disabled(!ready)
            if current == nil {
                Text("The installed signing identity couldn't be matched. Refresh in your original installer.")
            } else if !signer.isSignedIn || signer.pairing == .none {
                Text("Sign in to SideStore above and import this device’s pairing file below.")
            }
            Button("Open SideStore", systemImage: "arrow.up.forward.app") {
                guard let url = URL(string: "sidestore://") else { return }
                UIApplication.shared.open(url) { opened in
                    if !opened { errorMessage = "Open your original installer and refresh Kestrel OS there." }
                }
            }
        } header: { Text("Kestrel OS · Manual refresh (experimental)") } footer: {
            Text("Keep the original IPA in Files. This sends it to the embedded SideStore for re-signing and reinstallation. Reopen Kestrel and check its expiry here. If SideStore installed Kestrel, you can also use My Apps in that copy of SideStore.")
        }
        .confirmationDialog("Reinstall Kestrel OS?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Select Original IPA") { picking = true }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Back up first. Use the same Apple Account and team, Wi-Fi, and LocalDevVPN. Only select your trusted original IPA. Matching version labels do not prove the file is authentic. A different identity can create a separate app or lose access to data.")
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.data]) { result in
            switch result {
            case .success(let url): start(url)
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .alert("Refresh Kestrel OS", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
    }

    private func start(_ url: URL) {
        guard ready, let actual = current, let info = Bundle.main.infoDictionary,
              let revision = info["KestrelRevision"] as? String, let edition = info["KestrelEdition"] as? String else {
            errorMessage = "Check your account and pairing, or refresh with your original installer."
            return
        }
        preparing = true
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("Renew-" + UUID().uuidString, isDirectory: true)
        let copy = temp.appendingPathComponent("Kestrel.ipa")
        Task {
            defer { preparing = false; try? FileManager.default.removeItem(at: temp) }
            let last = receipt
            do {
                try await Task.detached(priority: .userInitiated) {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    guard url.pathExtension.lowercased() == "ipa",
                          try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { throw KSignError.notIPA }
                    try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
                    try FileManager.default.copyItem(at: url, to: copy)
                    guard let root = ipaPeekBundle(copy.path, temp.appendingPathComponent("check").path),
                          let metadata = NSDictionary(contentsOfFile: root + "/Info.plist") as? [String: Any],
                          KV2Rules.matchesBuild(metadata, build: revision, edition: edition) else {
                        throw KSignError.engine("Choose the original IPA for the exact build and edition currently installed.")
                    }
                }.value
                receipt = try JSONEncoder().encode(actual)
                try await signer.open(installing: copy)
            } catch {
                receipt = last
                errorMessage = error.localizedDescription
            }
        }
    }
}
