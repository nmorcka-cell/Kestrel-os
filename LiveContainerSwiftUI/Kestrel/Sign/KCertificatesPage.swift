import SwiftUI
import UniformTypeIdentifiers

/// Certificates and provisioning profiles: add, inspect, pick, back up.
@available(iOS 26.0, *)
struct KCertificatesPage: View {
    private enum Picking { case certificate, profile, backup }

    @ObservedObject private var store = KCertificateStore.shared
    @ObservedObject private var profiles = KProfileStore.shared
    @State private var picking: Picking = .certificate
    @State private var isPicking = false
    @State private var file: KPickedCertificate?
    @State private var backup: KPickedCertificate?
    @State private var makingBackup = false
    @State private var problem: String?

    private var types: [UTType] {
        switch picking {
        case .certificate: [.p12, .pkcs12]
        case .profile: [UTType(filenameExtension: "mobileprovision") ?? .data, .data]
        case .backup: [UTType(filenameExtension: KCertificateBackup.fileExtension) ?? .data, .data]
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(store.certificates) { certificate in
                    NavigationLink(value: certificate.id) { row(certificate) }
                }
                Button("Add a Certificate (.p12)", systemImage: "plus") { pick(.certificate) }
            } header: {
                Text("Certificates")
            } footer: {
                Text("Kept in this device's Keychain. The app engine keeps its own copy of the one in use, with its password, in Kestrel's private storage, because it needs it each time an app opens.")
            }

            Section {
                if let own = profiles.kestrels { KProfileRow(profile: own) }
                ForEach(profiles.profiles) { profile in
                    KProfileRow(profile: profile)
                        .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { profiles.remove(profile) } }
                }
                Button("Add a Profile (.mobileprovision)", systemImage: "plus") { pick(.profile) }
            } header: {
                Text("Provisioning Profiles")
            } footer: {
                Text("Apps run inside Kestrel OS, so they use Kestrel's own profile. Profiles you add show which certificate and devices they cover, and when they run out. They can't be put into apps here.")
            }

            Section {
                Button("Back Up Certificates", systemImage: "lock.doc") { makingBackup = true }.disabled(store.certificates.isEmpty)
                Button("Restore a Backup", systemImage: "arrow.counterclockwise") { pick(.backup) }
            } header: {
                Text("Backup")
            } footer: {
                Text("A backup holds your private keys, locked with a password you choose. Anyone with the file and that password can sign as you.")
            }

            Section("Where Do I Get One?") {
                DisclosureGroup("From SideStore") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("1. Open the SideStore that installed Kestrel OS.")
                        Text("2. Go to Settings and tap Export Signing Certificate.")
                        Text("3. Pick a password and save the .p12 to Files.")
                        Text("4. Come back, tap Add a Certificate, and type that password.")
                        Button("Open SideStore", systemImage: "arrow.up.forward.app") {
                            guard let url = URL(string: "sidestore://") else { return }
                            UIApplication.shared.open(url) { if !$0 { problem = "SideStore didn't open. Open it from your Home Screen." } }
                        }
                        .buttonStyle(.glass)
                    }
                    .font(.callout)
                    .padding(.vertical, 6)
                }
            }
        }
        .navigationTitle("Certificates")
        .kPage()
        .navigationDestination(for: UUID.self) { KCertificateDetail(id: $0) }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: types) { result in picked(result) }
        .sheet(item: $file) { KAddCertificateSheet(file: $0) }
        .sheet(item: $backup) { file in
            KBackupPasswordSheet(title: "Restore a Backup", isNew: false) { password in
                let count = try await KCertificateBackup.restore(file.data, password: password)
                problem = count == 0 ? "Every certificate in this backup is already here." : count == 1 ? "Restored 1 certificate." : "Restored \(count) certificates."
                return nil
            }
        }
        .sheet(isPresented: $makingBackup) {
            KBackupPasswordSheet(title: "Back Up Certificates", isNew: true) { try await KCertificateBackup.make(password: $0) }
        }
        .reportsTrouble(.signing, code: "CERTIFICATE", problem, doing: "Managing certificates in Kestrel Sign")
        .alert("Kestrel Sign", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func row(_ certificate: KSignCertificate) -> some View {
        HStack(spacing: 14) {
            Image(systemName: certificate.state.symbol)
                .font(.title2)
                .foregroundStyle(certificate.state.color)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(certificate.name).font(.headline).lineLimit(2)
                Text(certificate.state.label).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if store.activeID == certificate.id {
                Text("In Use").font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 5).background(.green.opacity(0.2), in: .capsule)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func pick(_ kind: Picking) {
        picking = kind
        isPicking = true
    }

    private func picked(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            switch picking {
            case .certificate: file = KPickedCertificate(name: url.lastPathComponent, data: data)
            case .profile: try profiles.add(data)
            case .backup: backup = KPickedCertificate(name: url.lastPathComponent, data: data)
            }
        } catch {
            problem = error.localizedDescription
        }
    }
}

struct KPickedCertificate: Identifiable {
    let id = UUID()
    let name: String
    let data: Data
}

/// Asks for a .p12's password and adds it.
@available(iOS 26.0, *)
struct KAddCertificateSheet: View {
    let file: KPickedCertificate
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = KCertificateStore.shared
    @State private var password = ""
    @State private var problem: String?
    @State private var isWorking = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("File", value: file.name)
                    SecureField("Password", text: $password)
                        .focused($focused)
                        .textContentType(.password)
                        .submitLabel(.done)
                        .onSubmit(add)
                } footer: {
                    Text("The password you picked when you exported it. Leave it empty if there was none.")
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) }
                }
            }
            .navigationTitle("Add Certificate")
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if isWorking { ProgressView() } else { Button("Add", action: add) }
                }
            }
            .onAppear { focused = true }
        }
        .interactiveDismissDisabled(isWorking)
        .presentationDetents([.medium, .large])
    }

    private func add() {
        guard !isWorking else { return }
        isWorking = true
        problem = nil
        Task {
            defer { isWorking = false }
            do {
                let certificate = try await store.add(file.data, password: password)
                password = ""
                // The first usable one goes straight into use.
                if store.active == nil && certificate.canSign { try await store.use(certificate) }
                dismiss()
            } catch {
                withAnimation { problem = error.localizedDescription }
            }
        }
    }
}

/// One certificate: what it says, what's wrong with it, and what to do.
@available(iOS 26.0, *)
struct KCertificateDetail: View {
    let id: UUID
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = KCertificateStore.shared
    @ObservedObject private var profiles = KProfileStore.shared
    @ObservedObject private var shared = DataManager.shared.model
    @State private var name = ""
    @State private var problem: String?
    @State private var isWorking = false
    @State private var asksToSign = false
    @State private var asksToDelete = false

    var body: some View {
        if let certificate = store.certificates.first(where: { $0.id == id }) {
            let isActive = store.activeID == id
            Form {
                Section {
                    HStack(spacing: 20) {
                        KExpiryRing(starts: certificate.starts, expires: certificate.expires)
                        VStack(alignment: .leading, spacing: 6) {
                            Label(certificate.state.label, systemImage: certificate.state.symbol).font(.headline).foregroundStyle(certificate.state.color)
                            if isActive { Text("Kestrel signs apps with this one.").font(.subheadline).foregroundStyle(.secondary) }
                        }
                    }
                    .padding(.vertical, 6)
                    if let advice = advice(certificate) { Text(advice).font(.callout) }
                }
                Section {
                    if !isActive {
                        Button { use(certificate) } label: {
                            HStack { Text("Use This Certificate").bold(); if isWorking { Spacer(); ProgressView() } }
                        }
                        .disabled(!certificate.canSign || isWorking)
                    } else {
                        Button { test() } label: {
                            HStack { Text("Test Signing"); if store.engine.isCheckingSetup { Spacer(); ProgressView() } }
                        }
                        .disabled(store.engine.isCheckingSetup)
                        testResult
                        LabeledContent("Apple's records", value: appleSays)
                    }
                }
                Section("Details") {
                    TextField("Name", text: $name).onSubmit { store.rename(certificate, to: name) }
                    LabeledContent("Team", value: certificate.teamID)
                    if let starts = certificate.starts { LabeledContent("Valid from", value: starts.formatted(date: .abbreviated, time: .omitted)) }
                    LabeledContent("Expires", value: certificate.expires?.formatted(date: .abbreviated, time: .shortened) ?? "Not readable")
                    if let serial = certificate.serial { LabeledContent("Serial number", value: serial) }
                    LabeledContent("Added", value: certificate.added.formatted(date: .abbreviated, time: .omitted))
                }
                .textSelection(.enabled)
                let matching = profiles.profiles.filter { certificate.fingerprint.map($0.certificates.contains) ?? false }
                if !matching.isEmpty { Section("Profiles That List It") { ForEach(matching) { KProfileRow(profile: $0) } } }
                Section { Button("Remove Certificate", role: .destructive) { asksToDelete = true } }
            }
            .navigationTitle(certificate.name)
            .kPage()
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { name = certificate.name }
            .onDisappear { if name != certificate.name { store.rename(certificate, to: name) } }
            .task(id: isActive) { if isActive { await store.engine.checkCertificateIfNeeded() } }
            .confirmationDialog("Sign your installed apps with this certificate?", isPresented: $asksToSign, titleVisibility: .visible) {
                Button("Sign \(shared.apps.count) Apps") { KSignQueue.shared.resign(shared.apps.filter { !$0.appInfo.dontSign }) }
                Button("Later", role: .cancel) {}
            } message: {
                Text("Apps signed with the old certificate may stop opening until they are signed again.")
            }
            .confirmationDialog("Remove \(certificate.name)?", isPresented: $asksToDelete, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    store.remove(certificate)
                    dismiss()
                }
            } message: {
                Text(isActive ? "Kestrel can't sign apps until you use another certificate." : "Its private key is deleted from this device.")
            }
            .reportsTrouble(.signing, code: "CERTIFICATE", problem, doing: "Adding a certificate in Kestrel Sign")
            .alert("Couldn't use this certificate", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        } else {
            ContentUnavailableView("Certificate Removed", systemImage: "xmark.seal")
        }
    }

    private func advice(_ certificate: KSignCertificate) -> String? {
        switch certificate.state {
        case .ready: nil
        case .expiring: "Get a new certificate before it runs out, add it here, then sign your apps again."
        case .expired: KSignError.expired(certificate.name).localizedDescription
        case .otherTeam(let kestrel): KSignError.otherTeam(certificate: certificate.teamID, kestrel: kestrel).localizedDescription
        }
    }

    @ViewBuilder private var testResult: some View {
        switch store.engine.result(for: .signing) {
        case .passed: Label("iOS accepts apps signed with it.", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed(let reason): Label(reason, systemImage: "xmark.circle.fill").foregroundStyle(.red)
        default: EmptyView()
        }
    }

    private var appleSays: String {
        switch store.engine.validity {
        case .unknown: "Not asked yet"
        case .checking: "Asking…"
        case .valid: "Valid"
        case .revoked: "Revoked. Apps signed with it won't open"
        case .unavailable: "No answer right now"
        }
    }

    private func use(_ certificate: KSignCertificate) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await store.use(certificate)
                asksToSign = !shared.apps.isEmpty
            } catch {
                problem = error.localizedDescription
            }
        }
    }

    private func test() {
        Task {
            await store.engine.checkSetup()
            await store.engine.checkCertificateIfNeeded()
        }
    }
}

@available(iOS 26.0, *)
struct KProfileRow: View {
    let profile: KProvisioningProfile
    @State private var isOpen = false

    private var devices: String {
        guard let count = profile.deviceCount else { return "Any device" }
        return count == 1 ? "1 device" : "\(count) devices"
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isOpen) {
            LabeledContent("App ID", value: profile.appID ?? "Not given")
            LabeledContent("Team", value: profile.teamName.map { "\($0) (\(profile.teamID))" } ?? profile.teamID)
            LabeledContent("Covers", value: devices)
            LabeledContent("Certificates listed", value: "\(profile.certificates.count)")
            if !profile.entitlements.isEmpty { LabeledContent("Permissions", value: profile.entitlements.joined(separator: ", ")) }
        } label: {
            HStack(spacing: 14) {
                KExpiryRing(starts: profile.created, expires: profile.expires, size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(profile.isKestrels ? "Kestrel OS" : profile.name).font(.headline).lineLimit(1)
                    Text(profile.isExpired ? "Expired" : profile.expires.map { "Until \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "No end date")
                        .font(.caption)
                        .foregroundStyle(profile.isExpired ? .red : .secondary)
                }
            }
        }
        .textSelection(.enabled)
    }
}

/// Asks for a backup's password. `work` returns a file to share, or nil.
@available(iOS 26.0, *)
struct KBackupPasswordSheet: View {
    let title: String
    let isNew: Bool
    let work: (String) async throws -> URL?

    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var again = ""
    @State private var problem: String?
    @State private var isWorking = false
    @State private var file: URL?

    private var isReady: Bool { isNew ? password.count >= KCertificateBackup.minimumPassword && password == again : !password.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Backup password", text: $password)
                    if isNew { SecureField("Same password again", text: $again) }
                } footer: {
                    Text(isNew ? "At least \(KCertificateBackup.minimumPassword) characters. Kestrel can't recover it if you forget it." : "The password you picked when you made the backup.")
                }
                if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) } }
                Section {
                    if let file {
                        ShareLink(item: file) { Label("Save or Share the Backup", systemImage: "square.and.arrow.up") }
                    } else {
                        Button(action: run) {
                            HStack { Text(isNew ? "Make Backup" : "Restore").bold(); if isWorking { Spacer(); ProgressView() } }
                        }
                        .disabled(!isReady || isWorking)
                    }
                }
            }
            .navigationTitle(title)
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(file == nil ? "Cancel" : "Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .onDisappear { if let file { try? FileManager.default.removeItem(at: file) } }
    }

    private func run() {
        isWorking = true
        problem = nil
        Task {
            defer { isWorking = false }
            do {
                file = try await work(password)
                password = ""
                again = ""
                if file == nil { dismiss() }
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}
