import SwiftUI

/// Settings > Apps & Signing: where signing stands, and the way to Kestrel
/// Sign, where all of it is done.
@available(iOS 26.0, *)
struct KSignSettingsSection: View {
    @ObservedObject private var store = KCertificateStore.shared

    /// Whether the separate Zeus app is on this device.
    static var usesZeus: Bool { ZeusConnection.zeusURL.map(UIApplication.shared.canOpenURL) ?? false }

    var body: some View {
        Section {
            HStack(spacing: 14) {
                AppIcon(app: .sign, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.active?.name ?? "No certificate").font(.headline)
                    Text(store.active?.state.label ?? "Apps can't be signed until you add one.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Button("Install an App (.ipa)", systemImage: "square.and.arrow.down.on.square") { OSState.shared.open(.sign, payload: "apps") }
            Button("Certificates and Profiles", systemImage: "checkmark.seal") { OSState.shared.open(.sign, payload: "certificates") }
        } header: {
            Text("Kestrel Sign")
        } footer: {
            Text("Kestrel Sign keeps your certificates, .ipa files, signing queue and history.")
        }
        .task { await store.refresh() }
    }
}
