// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A decoration stays inside Kestrel. The original app and its IPA stay untouched.
@available(iOS 26.0, *)
struct CreativeIconChooser: View {
    var makePNG: () -> Data?
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var shared = DataManager.shared.model
    @AppStorage(KStudio.revisionKey) private var revision = 0
    @State private var filter = ""
    @State private var pending: Choice?
    @State private var problem: String?

    private struct Choice: Identifiable {
        let name: String
        let key: String
        let reset: Bool
        var id: String { key }
    }

    private func matches(_ title: String) -> Bool {
        filter.isEmpty || title.localizedCaseInsensitiveContains(filter)
    }

    /// Imported items can have arbitrary metadata. Accept only a simple file stem.
    static func validKey(_ key: String) -> Bool {
        !key.isEmpty && key.utf8.count <= 240 && !key.hasPrefix(".") &&
        key.utf8.allSatisfy { char in
            (48...57).contains(char) || (65...90).contains(char) || (97...122).contains(char) ||
                char == 46 || char == 45 || char == 95
        }
    }

    @ViewBuilder
    private func row(_ name: String, key: String, symbol: String) -> some View {
        if Self.validKey(key), matches(name) {
            let current = KStudio.iconImage(for: key, revision: revision)
            HStack(spacing: 12) {
                if let current {
                    Image(uiImage: current).resizable().scaledToFill()
                        .frame(width: 38, height: 38)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                } else {
                    Image(systemName: symbol).frame(width: 38, height: 38)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 9))
                }
                Text(name).lineLimit(2)
                Spacer()
                if current != nil {
                    Button("Reset") { pending = Choice(name: name, key: key, reset: true) }
                        .buttonStyle(.borderless)
                }
                Button("Apply") { pending = Choice(name: name, key: key, reset: false) }
                    .buttonStyle(.bordered)
            }
        }
    }

    private func commit(_ change: Choice) {
        guard Self.validKey(change.key) else { return }
        if change.reset {
            KStudio.removeIcon(for: change.key)
            if KStudio.iconImage(for: change.key, revision: UserDefaults.standard.integer(forKey: KStudio.revisionKey)) != nil {
                problem = "The custom icon could not be removed."
            }
        } else if let bytes = makePNG(), KStudio.setIcon(bytes, for: change.key) {
            dismiss()
        } else {
            problem = "Couldn’t save this icon. Your original app is unchanged."
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Kestrel apps") {
                    ForEach(AppID.allCases.filter { $0 != .apps }) { app in
                        row(app.name, key: app.rawValue, symbol: app.symbol)
                    }
                }
                if !KWebPin.all().isEmpty {
                    Section("Web apps") {
                        ForEach(KWebPin.all()) { pin in
                            row(pin.title, key: pin.homeID, symbol: pin.symbol)
                        }
                    }
                }
                if !shared.apps.isEmpty {
                    Section("Installed apps") {
                        ForEach(shared.apps, id: \.self) { app in
                            if !app.uiIsHidden, let key = app.appInfo.bundleIdentifier(), !key.lowercased().hasPrefix("web-"), !AppID.allCases.contains(where: { $0.rawValue.lowercased() == key.lowercased() }) {
                                row(app.displayName, key: key, symbol: "app")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Choose an app")
            .navigationBarTitleDisplayMode(.inline)
            .scrollContentBackground(.visible)
            .searchable(text: $filter, prompt: "Search apps")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
            .alert(item: $pending) { change in
                Alert(title: Text(change.reset ? "Reset \(change.name)?" : "Use on \(change.name)?"),
                      message: Text(change.reset ? "This removes its custom icon in Kestrel." : "This replaces the current icon in Kestrel for all copies of this app."),
                      primaryButton: .default(Text(change.reset ? "Reset" : "Apply")) { commit(change) },
                      secondaryButton: .cancel())
            }
            .alert("Icon change failed", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK") { problem = nil }
            } message: { Text(problem ?? "") }
        }
    }
}
