// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI
import UniformTypeIdentifiers

/// Kestrel Sign > Home Screen: sign in, set up, and put apps on the iPad's own
/// Home Screen.
@available(iOS 26.0, *)
struct KSideloadPage: View {
    private enum Picking { case pairing, ipa }
    private enum Question: Identifiable {
        case open(KIPA?)
        case unready(KIPA?, String)
        case signOut
        var id: String {
            switch self {
            case .open: "open"
            case .unready: "unready"
            case .signOut: "signOut"
            }
        }
    }

    @ObservedObject private var signer = KSigner.shared
    @ObservedObject private var library = KIPALibrary.shared
    @ObservedObject private var store = KCertificateStore.shared
    @Environment(\.scenePhase) private var phase
    @State private var picking: Picking = .ipa
    @State private var isPicking = false
    @State private var question: Question?
    @State private var problem: String?

    /// The running app has its own profile check, separate from the signer database.
    private var signed: [SignedApp] {
        SigningWidgetState.shared.apps.filter { !KV2Rules.isHost($0.id, signedID: Bundle.main.bundleIdentifier) }
    }

    var body: some View {
        Form {
            if signer.isAvailable {
                hero
                KRenewalSection()
                setUp
                install
                if !signed.isEmpty { installed }
                limits
                account
            } else {
                Section { Label("This copy of Kestrel OS came without the signer. Install it again from the release page.", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
        }
        .navigationTitle("Home Screen")
        .kPage()
        .onAppear { signer.refresh() }
        .onChange(of: phase) { if phase == .active { signer.refresh() } }
        .refreshable { signer.refresh() }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: picking == .ipa ? [.ipa, .tipa] : [.data, .propertyList, .item]) { result in picked(result) }
        .alert(title, isPresented: Binding(get: { question != nil }, set: { if !$0 { question = nil } }), presenting: question) { buttons(for: $0) } message: { Text(message(for: $0)) }
        .alert("Kestrel Sign", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    // MARK: Sections

    private var hero: some View {
        Section {
            HStack(spacing: 16) {
                KSymbolTile(symbol: "apps.ipad", color: .blue, size: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text(signer.account.map { "Signed in as \($0)" } ?? "Not signed in").font(.headline)
                    Text("Signs an .ipa with your Apple Account and installs it on your iPad's own Home Screen, outside Kestrel OS.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 6)
            Button { ask(nil) } label: {
                HStack {
                    Label(signer.isSignedIn ? "Open the Signer" : "Sign In With Your Apple Account", systemImage: signer.isSignedIn ? "arrow.up.forward.app" : "person.badge.key.fill").bold()
                    Spacer()
                    if signer.isBusy { ProgressView() }
                }
            }
            .disabled(signer.isBusy)
        } footer: {
            Text(signer.isSignedIn
                 ? "The signer opens in Kestrel's place. Tap Kestrel OS at the top left of My Apps to come back."
                 : "The signer opens in Kestrel's place. In it, go to Settings and tap Sign In. Tap Kestrel OS at the top left of My Apps to come back.")
        }
    }

    private var setUp: some View {
        Section {
            step("LocalDevVPN", signer.isTunnelUp ? "Connected" : "Get it from the App Store and tap Connect. Keep it and Wi-Fi on while you install or refresh.", done: signer.isTunnelUp) {
                Button("Open") {
                    guard let url = URL(string: "localdevvpn://enable?scheme=kestrelos") else { return }
                    UIApplication.shared.open(url) { if !$0 { problem = "LocalDevVPN isn't installed. It's free in the App Store." } }
                }
            }
            step("Pairing file", pairingText, done: signer.pairing != .none) {
                Menu("Import") {
                    Button("Choose a File", systemImage: "folder") { pick(.pairing) }
                    if signer.canUseJITPairing {
                        Button("Use the One From JIT", systemImage: "bolt") { run { try signer.importPairing(from: ZCJITModule.pairingImportURL) } }
                    }
                    if signer.pairing != .none {
                        Button("Remove", systemImage: "trash", role: .destructive) { signer.removePairing() }
                    }
                }
            }
            NavigationLink { KAnisettePage() } label: {
                step("Anisette", signer.choice.onDevice ? "Made on this iPad" : signer.server.name, done: true) { EmptyView() }
            }
            step("Certificate", certificateText, done: signer.hasCertificate) {
                if !signer.hasCertificate && store.active?.canSign == true {
                    Button("Use Mine") { run { try signer.shareCertificate() } }
                }
            }
        } header: {
            Text("Set Up")
        } footer: {
            Text("Kestrel OS can't see a LocalDevVPN that uses an address of your own choosing, so it may be connected without a tick here.")
        }
    }

    private var pairingText: String {
        switch signer.pairing {
        case .none: "Lets the signer talk to your iPad's installer. Make one on a computer with iloader."
        case .remote: "Imported"
        case .lockdown: "Imported, the older kind. If installing fails, make a new one with iloader."
        }
    }

    private var certificateText: String {
        if signer.hasCertificate { return "The signer has one" }
        if store.active?.canSign == true { return "Use the one in Kestrel Sign, so none has to be made or revoked." }
        return "Export the one from your SideStore and add it under Certificates first. Otherwise signing in may make a new one, or ask to revoke the old one."
    }

    private var install: some View {
        Section {
            ForEach(library.items.filter { $0.isEncrypted != true }.prefix(20)) { item in
                NavigationLink { KEntitlementsPage(ipa: item).kPage() } label: {
                    HStack(spacing: 14) {
                        KIPAIcon(ipa: item, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name + (item.isEditedCopy == true ? " · Edited" : "")).font(.headline).lineLimit(1)
                            Text(item.bundleID).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            Text("\(item.version) · \(item.size.formatted(.byteCount(style: .file)))").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Button("Install") { ask(item) }.buttonStyle(.glass).disabled(signer.isBusy)
                    }
                }
            }
            Button("Import an .ipa", systemImage: "plus") { pick(.ipa) }
        } header: {
            Text("Install on the Home Screen")
        } footer: {
            Text("Tap an app for its entitlements, like Game Center. Kestrel hands the file to the signer, which asks once more before it installs. App Store files are encrypted and can't be signed.")
        }
    }

    private var installed: some View {
        Section {
            ForEach(signed) { app in
                HStack(spacing: 14) {
                    KExpiryRing(starts: app.refreshedDate, expires: app.expirationDate, size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name).font(.headline).lineLimit(1)
                        Text(app.isExpired ? "Expired. Refresh it to open it again." : "Works until \(app.expirationDate.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(app.isExpired ? .red : .secondary)
                    }
                }
            }
            Button("Refresh in the Signer", systemImage: "arrow.triangle.2.circlepath") { ask(nil) }
        } header: {
            Text("Signed by Kestrel Sign")
        } footer: {
            Text("Choose My Apps → Refresh All in the signer before apps expire. Check the separate Kestrel OS section above to verify this app’s own expiry.")
        }
    }

    private var limits: some View {
        Section("With a Free Apple Account") {
            Label("Apps work for 7 days, then need a refresh.", systemImage: "calendar")
            Label("3 of these apps can be on your iPad at once. Kestrel OS and SideStore each count as one.", systemImage: "3.circle")
            Label("Kestrel Standard has no extensions. Each separate app installed on the iPad Home Screen needs its own App ID. Apps installed inside Kestrel use the host.", systemImage: "number")
        }
    }

    private var account: some View {
        Section {
            DisclosureGroup("Where your sign-in goes") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Sign in only in the embedded SideStore interface. Only run apps and tweaks you trust in Kestrel. They share the host’s security boundary. Never share passwords, codes or pairing files.")
                    Text("The signer keeps your Apple Account address, password and session in this iPad's Keychain, so it can refresh apps later. If iCloud Keychain is on, iCloud may carry them to your other devices, encrypted.")
                    Text("Apps you run inside Kestrel OS run with Kestrel's own rights, so one made to do harm could read what Kestrel saves. Only run apps you trust, and sign out when you don't need the signer. Tweaks from Perch are never loaded into it.")
                }
                .font(.callout)
                .padding(.vertical, 6)
            }
            if signer.isSignedIn || signer.hasCertificate {
                Button("Sign Out", role: .destructive) { question = .signOut }
            }
        } header: {
            Text("Account")
        } footer: {
            Text("Signing in and installing are done by SideStore's open-source engine (AGPL-3.0), which comes inside Kestrel OS. It isn't made or endorsed by Apple. See Credits.")
        }
    }

    // MARK: Actions

    private func step(_ title: String, _ detail: String, done: Bool, @ViewBuilder action: () -> some View) -> some View {
        HStack(spacing: 14) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(done ? .green : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            action().buttonStyle(.glass)
        }
        .accessibilityElement(children: .contain)
        .accessibilityValue(done ? "Done" : "Not done")
    }

    /// Names what is still missing, then warns about certificates once.
    private func ask(_ ipa: KIPA?) {
        signer.refresh()
        var missing: [String] = []
        if signer.pairing == .none { missing.append("a pairing file") }
        if !signer.isTunnelUp { missing.append("LocalDevVPN connected") }
        if ipa != nil, !missing.isEmpty {
            question = .unready(ipa, missing.formatted(.list(type: .and)))
        } else if !signer.hasCertificate || !KSigner.hasWarned {
            question = .open(ipa)
        } else {
            open(ipa)
        }
    }

    private var title: String {
        switch question {
        case .open: "Before You Sign In"
        case .unready: "Not Set Up Yet"
        case .signOut: "Sign Out?"
        case nil: ""
        }
    }

    private func message(for question: Question) -> String {
        switch question {
        case .open:
            "Signing in can make a new certificate at Apple. If you already have one, the signer may ask to revoke it. Revoking stops every app signed with it, SideStore and Kestrel OS included, until each is signed again. If it asks, choose Cancel unless you're sure."
                + (store.active?.canSign == true && !signer.hasCertificate ? "\n\nUse My Certificate avoids this while your certificate is still good at Apple." : "")
        case .unready(_, let missing):
            "Installing needs \(missing). You can open the signer now, but the install will fail until that's done."
        case .signOut:
            "This removes your Apple Account address, password, session, the signer's certificate copy and its anisette identity from the Keychain. Installed apps keep working until they expire. Certificates under Kestrel Sign > Certificates stay."
        }
    }

    @ViewBuilder private func buttons(for question: Question) -> some View {
        switch question {
        case .open(let ipa):
            if store.active?.canSign == true && !signer.hasCertificate {
                Button("Use My Certificate") {
                    run {
                        try signer.shareCertificate()
                        open(ipa)
                    }
                }
            }
            Button("Continue") { open(ipa) }
            Button("Cancel", role: .cancel) {}
        case .unready(let ipa, _):
            Button("Open Anyway") { Task {
                // The first alert has to be gone before the next can show.
                try? await Task.sleep(for: .milliseconds(500))
                self.question = .open(ipa)
            } }
            Button("Cancel", role: .cancel) {}
        case .signOut:
            Button("Sign Out", role: .destructive) { run { try signer.signOut() } }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func open(_ ipa: KIPA?) {
        Task {
            do {
                try await signer.open(installing: ipa?.url, as: ipa.map { KEntitlements.edits(for: $0.bundleID) } ?? KEntitlementEdits())
            } catch {
                problem = error.localizedDescription
            }
        }
    }

    private func run(_ work: () throws -> Void) {
        do {
            try work()
        } catch {
            problem = error.localizedDescription
        }
    }

    private func pick(_ kind: Picking) {
        picking = kind
        isPicking = true
    }

    private func picked(_ result: Result<URL, Error>) {
        switch (result, picking) {
        case (.failure(let error), _): problem = error.localizedDescription
        case (.success(let url), .pairing): run { try signer.importPairing(from: url) }
        case (.success(let url), .ipa):
            Task {
                let problems = await library.add([url])
                if !problems.isEmpty { problem = problems.joined(separator: "\n\n") }
            }
        }
    }
}

/// Kestrel Sign > Home Screen > Anisette: which server helps with the sign-in.
@available(iOS 26.0, *)
struct KAnisettePage: View {
    private enum Answer: Equatable { case testing, took(Int), failed(String) }

    @ObservedObject private var signer = KSigner.shared
    @State private var answers: [String: Answer] = [:]
    @State private var isAdding = false
    @State private var isUpdating = false
    @State private var asksToReset = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Toggle("Make it on this iPad", isOn: Binding(get: { signer.choice.onDevice }, set: { on in change { $0.onDevice = on } }))
            } footer: {
                Text("Then no server is asked. The signer downloads the parts it needs the first time. SideStore's own help says to turn this off if signing in fails.")
            }
            Section {
                ForEach(signer.servers) { server in row(server) }
                Button("Add a Server", systemImage: "plus") { isAdding = true }
                Button { update() } label: {
                    HStack {
                        Label("Get SideStore's List", systemImage: "arrow.clockwise")
                        Spacer()
                        if isUpdating { ProgressView() }
                    }
                }
                .disabled(isUpdating)
            } header: {
                Text("Servers")
            } footer: {
                Text("Press and hold a server to test or remove it.")
            }
            .disabled(signer.choice.onDevice)
            Section {
                Toggle("Try Others if It Fails", isOn: Binding(get: { signer.choice.tryOthers }, set: { on in change { $0.tryOthers = on } }))
            } footer: {
                Text("Off means only the server you picked is ever asked.")
            }
            .disabled(signer.choice.onDevice)
            Section("What an Anisette Server Gets") {
                Label("A made-up device ID, and the anisette data Apple gave for it.", systemImage: "number")
                Label("Your IP address, as any website does.", systemImage: "network")
                Label("Never your Apple Account address, your password or your two-factor code.", systemImage: "lock.fill")
            }
            Section {
                Button("Reset Anisette Data", role: .destructive) { asksToReset = true }
            } footer: {
                Text("Helps when Apple refuses the sign-in with error 503, -22441 or -45063, or after you change servers. Apple asks for a code again after it.")
            }
        }
        .navigationTitle("Anisette")
        .kPage()
        .sheet(isPresented: $isAdding) { KAddAnisetteSheet() }
        .alert("Reset Anisette Data?", isPresented: $asksToReset) {
            Button("Reset", role: .destructive) {
                do { try signer.resetAnisette() } catch { problem = error.localizedDescription }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your sign-in stays, but Apple will want a new two-factor code.")
        }
        .alert("Anisette", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func row(_ server: KAnisetteServer) -> some View {
        Button { change { $0.server = server.address } } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(server.name).foregroundStyle(Color.primary)
                    Text(URL(string: server.address)?.host() ?? server.address).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                switch answers[server.address] {
                case .testing: ProgressView()
                case .took(let time): Text("\(time) ms").font(.caption).foregroundStyle(.green).monospacedDigit()
                case .failed: Text("No answer").font(.caption).foregroundStyle(.red)
                case nil: EmptyView()
                }
                if signer.choice.server == server.address { Image(systemName: "checkmark").bold().foregroundStyle(.tint) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(signer.choice.server == server.address ? .isSelected : [])
        .contextMenu {
            Button("Test", systemImage: "gauge") { test(server) }
            if server.isCustom == true { Button("Remove", systemImage: "trash", role: .destructive) { signer.remove(server) } }
        }
        // Only the chosen server is asked unless the person asks for more.
        .task(id: signer.choice.server) { if !signer.choice.onDevice, signer.choice.server == server.address, answers[server.address] == nil { test(server) } }
    }

    private func change(_ edit: (inout KAnisetteChoice) -> Void) {
        var choice = signer.choice
        edit(&choice)
        signer.use(choice)
    }

    private func test(_ server: KAnisetteServer) {
        answers[server.address] = .testing
        Task {
            do { answers[server.address] = .took(try await KSigner.test(server.address)) }
            catch { answers[server.address] = .failed(error.localizedDescription) }
        }
    }

    private func update() {
        isUpdating = true
        Task {
            defer { isUpdating = false }
            do { try await signer.updateServers() } catch { problem = error.localizedDescription }
        }
    }
}

@available(iOS 26.0, *)
private struct KAddAnisetteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var address = ""
    @State private var problem: String?
    @State private var isWorking = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    TextField("https://", text: $address).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                } footer: {
                    Text("Only add a server you trust. It has to run anisette-v3-server, and Kestrel checks that it answers.")
                }
                if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) } }
            }
            .navigationTitle("Add a Server")
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if isWorking { ProgressView() } else { Button("Add", action: add).disabled(address.isEmpty) }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func add() {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await KSigner.shared.add(name: name, address: address)
                dismiss()
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}
