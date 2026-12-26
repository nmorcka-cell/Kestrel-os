//
//  KestrelSigningSettings.swift
//  Kestrel OS
//
//  Settings sections for installing .ipa apps and for the signing
//  certificate. Both use zContainer's own installer and certificate store,
//  the same ones its Settings use.
//

import SwiftUI
import UniformTypeIdentifiers

/// Install an .ipa from Files, through zContainer's installer.
@available(iOS 26.0, *)
struct KestrelInstallAppSection: View {
    @State private var picking = false
    @State private var problem: String?

    var body: some View {
        Section {
            Button {
                picking = true
            } label: {
                Label("Install an app (.ipa)", systemImage: "square.and.arrow.down.on.square")
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.ipa, .tipa], allowsMultipleSelection: true) { result in
                switch result {
                case .success(let urls):
                    guard !urls.isEmpty else { return }
                    guard let install = KestrelBridge.shared.installIPAs else {
                        problem = "The installer isn't ready yet. Open the Apps icon once, then try again."
                        return
                    }
                    install(urls)
                    KestrelBridge.shared.openContainer()
                case .failure(let error):
                    problem = error.localizedDescription
                }
            }
            .alert("Couldn't install", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        } header: {
            Text("Apps")
        } footer: {
            Text("Pick an .ipa in Files. It installs on the Apps screen, which opens so you can watch it. You can also open an .ipa with Kestrel OS from the Share menu.")
        }
    }
}

/// Add or remove the .p12 certificate apps are signed with.
@available(iOS 26.0, *)
struct KestrelCertificateSection: View {
    @State private var connection = ZeusConnection()
    @State private var picking = false
    @State private var pickedData: Data?
    @State private var pickedName = ""
    @State private var password = ""
    @State private var importing = false
    @State private var confirmRemove = false
    @State private var message: (title: String, text: String)?

    var body: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: connection.hasCertificate ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(connection.hasCertificate ? .green : .orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(connection.hasCertificate ? "Certificate added" : "No certificate")
                        .font(.body.weight(.semibold))
                    Text(connection.hasCertificate ? connection.summary : "Apps can't be signed until you add one.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 2)
            .alert(message?.title ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message?.text ?? "")
            }

            Button {
                picking = true
            } label: {
                if importing {
                    HStack { Text("Adding certificate…"); Spacer(); ProgressView() }
                } else {
                    Label(connection.hasCertificate ? "Replace Certificate (.p12 only)" : "Add Certificate (.p12 only)",
                          systemImage: "person.badge.key.fill")
                }
            }
            .disabled(importing)
            .fileImporter(isPresented: $picking, allowedContentTypes: [.p12]) { result in
                do {
                    let url = try result.get()
                    guard url.pathExtension.lowercased() == "p12" else {
                        message = ("Not a .p12 file", "Only .p12 certificate files can be added.")
                        return
                    }
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    password = ""
                    pickedName = url.lastPathComponent
                    pickedData = try Data(contentsOf: url)
                } catch {
                    message = ("Couldn't read the file", error.localizedDescription)
                }
            }
            .alert("Certificate password",
                   isPresented: Binding(get: { pickedData != nil }, set: { if !$0 { pickedData = nil } })) {
                SecureField("Password (if required)", text: $password)
                Button("Add") { addPicked() }
                Button("Cancel", role: .cancel) { password = ""; pickedData = nil }
            } message: {
                Text("Type the password for \(pickedName). Leave it empty if it has none.")
            }

            if connection.hasCertificate {
                Button(role: .destructive) {
                    confirmRemove = true
                } label: {
                    Label("Remove Certificate", systemImage: "trash")
                }
                .confirmationDialog("Remove the certificate?", isPresented: $confirmRemove, titleVisibility: .visible) {
                    Button("Remove Certificate", role: .destructive) {
                        connection.removeCertificate()
                    }
                } message: {
                    Text("New apps and tweaks can't be signed until you add a certificate again.")
                }
            }
            DisclosureGroup("Get the certificate from SideStore") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("1. Open SideStore (the one that installed Kestrel OS).")
                    Text("2. Go to Settings and tap Export Signing Certificate.")
                    Text("3. Pick a password and save the .p12 to Files.")
                    Text("4. Come back here, tap Add Certificate, pick that file and type the password.")
                    Button("Open SideStore") {
                        if let url = URL(string: "sidestore://") {
                            UIApplication.shared.open(url) { opened in
                                if !opened {
                                    message = ("SideStore didn't open", "Open SideStore yourself from the Home Screen of your iPad.")
                                }
                            }
                        }
                    }
                    .buttonStyle(.borderless)
                }
                .font(.callout)
                .padding(.vertical, 4)
            }
        } header: {
            Text("Signing certificate")
        } footer: {
            Text("Any .p12 certificate works, not only one from Zeus, as long as it's from the same team that signed Kestrel OS. That's an iOS rule: apps signed by another team won't open. Type its password if it has one.")
        }
        .onAppear { connection.reload() }
    }

    private func addPicked() {
        guard let data = pickedData else { return }
        let typed = password
        password = ""
        pickedData = nil
        importing = true
        Task {
            do {
                try await connection.importCertificate(data, password: typed)
                connection.reload()
                message = ("Certificate added", "Kestrel OS will sign apps and tweaks with it.")
            } catch {
                message = ("Couldn't add the certificate", "\(error.localizedDescription)\n\nCheck the password, and that the file is a .p12 certificate.")
            }
            importing = false
        }
    }
}
