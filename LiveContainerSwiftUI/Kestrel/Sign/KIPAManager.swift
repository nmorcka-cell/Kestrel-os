// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI
import UniformTypeIdentifiers

/// Imported .ipa files and the apps installed from them.
@available(iOS 26.0, *)
struct KIPAManager: View {
    private enum Shown: Hashable { case imported, installed }

    /// Goes to the page that installs on the iPad's own Home Screen.
    let showHomeScreen: () -> Void

    @ObservedObject private var library = KIPALibrary.shared
    @ObservedObject private var queue = KSignQueue.shared
    @ObservedObject private var store = KCertificateStore.shared
    @ObservedObject private var shared = DataManager.shared.model
    @State private var shown: Shown = .imported
    @State private var query = ""
    @State private var selection: Set<UUID> = []
    @State private var isSelecting = false
    @State private var picking = false
    @State private var detail: KIPA?
    @State private var problems: [String] = []

    private var items: [KIPA] {
        query.isEmpty ? library.items : library.items.filter { $0.name.localizedStandardContains(query) || $0.bundleID.localizedStandardContains(query) }
    }

    private var installed: [LCAppModel] {
        let apps = shared.apps.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        return query.isEmpty ? apps : apps.filter { $0.displayName.localizedStandardContains(query) || $0.bundleIdentifier.localizedStandardContains(query) }
    }

    var body: some View {
        List {
            Section {
                Picker("Show", selection: $shown.animation(.smooth)) {
                    Text("Imported").tag(Shown.imported)
                    Text("Installed").tag(Shown.installed)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            if store.active == nil {
                Section {
                    Label("Add a certificate first. Without one, nothing can be signed.", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            }
            if !queue.jobs.isEmpty {
                Section {
                    ForEach(queue.jobs) { KSignJobRow(job: $0) }
                    if queue.pending.isEmpty { Button("Clear") { queue.clearFinished() } }
                } header: {
                    Text("Queue")
                }
            }
            switch shown {
            case .imported: imported
            case .installed: installedList
            }
        }
        .searchable(text: $query, prompt: "Search Apps")
        .navigationTitle("Apps")
        .kPage()
        .toolbar { toolbar }
        .overlay {
            if shown == .imported && library.items.isEmpty && library.importing == 0 {
                ContentUnavailableView {
                    Label("No IPAs Yet", systemImage: "shippingbox")
                } description: {
                    Text("Import .ipa files from Files. They stay here, so you can install them again.")
                } actions: {
                    Button("Import IPA") { picking = true }.buttonStyle(.glassProminent)
                }
                .padding(.top, 120)
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.ipa, .tipa], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): Task { problems = await library.add(urls) }
            case .failure(let error): problems = [error.localizedDescription]
            }
        }
        .sheet(item: $detail) { KIPADetail(ipa: $0, showHomeScreen: showHomeScreen) }
        .alert("Some files need a look", isPresented: Binding(get: { !problems.isEmpty }, set: { if !$0 { problems = [] } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problems.joined(separator: "\n\n"))
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if shown == .imported {
            ToolbarItem(placement: .primaryAction) { Button("Import IPA", systemImage: "plus") { picking = true } }
            ToolbarItem(placement: .secondaryAction) {
                Button(isSelecting ? "Done Selecting" : "Select", systemImage: "checkmark.circle") {
                    withAnimation(.snappy) {
                        isSelecting.toggle()
                        selection = []
                    }
                }
            }
            if isSelecting {
                ToolbarItemGroup(placement: .bottomBar) {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        for item in library.items where selection.contains(item.id) { library.remove(item) }
                        selection = []
                    }
                    .disabled(selection.isEmpty)
                    Spacer()
                    Button(selection.isEmpty ? "Install" : "Install \(selection.count)", systemImage: "signature") {
                        queue.install(library.items.filter { selection.contains($0.id) })
                        withAnimation(.snappy) { isSelecting = false }
                        selection = []
                    }
                    .disabled(selection.isEmpty || store.active == nil)
                }
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button("Sign All Again", systemImage: "arrow.triangle.2.circlepath") { queue.resign(shared.apps.filter { !$0.appInfo.dontSign }) }
                    .disabled(store.active == nil || shared.apps.isEmpty || queue.isRunning)
            }
        }
    }

    @ViewBuilder private var imported: some View {
        if library.importing > 0 {
            Section { HStack(spacing: 12) { ProgressView(); Text(library.importing == 1 ? "Reading 1 file…" : "Reading \(library.importing) files…") } }
        }
        if !items.isEmpty {
            Section {
                ForEach(items) { item in row(item) }
            } footer: {
                Text("Installing signs the app with your certificate and adds it to Kestrel's Home Screen, where it runs inside Kestrel OS.")
            }
        }
    }

    private func row(_ item: KIPA) -> some View {
        let status = library.status(of: item, among: shared.apps + shared.hiddenApps)
        return Button {
            guard isSelecting else { return detail = item }
            guard status != .encrypted else { return }
            if !selection.insert(item.id).inserted { selection.remove(item.id) }
        } label: {
            HStack(spacing: 14) {
                if isSelecting {
                    Image(systemName: selection.contains(item.id) ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(selection.contains(item.id) ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .opacity(status == .encrypted ? 0.3 : 1)
                }
                KIPAIcon(ipa: item)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name + (item.isEditedCopy == true ? " · Edited" : "")).font(.headline).lineLimit(1)
                    Text("\(item.version) · \(item.size.formatted(.byteCount(style: .file)))").font(.caption).foregroundStyle(.secondary)
                    Text(status.label).font(.caption.weight(.medium)).foregroundStyle(status.color)
                }
                Spacer(minLength: 0)
                if !isSelecting && status != .encrypted { installButton(item, status) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection.contains(item.id) ? .isSelected : [])
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) { library.remove(item) }
        }
    }

    private func installButton(_ item: KIPA, _ status: KIPAStatus) -> some View {
        let title = switch status {
        case .update: "Update"
        case .installed: "Reinstall"
        default: "Install"
        }
        return Button(title) { queue.install([item]) }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .disabled(store.active == nil)
    }

    @ViewBuilder private var installedList: some View {
        if installed.isEmpty {
            Section { Text(query.isEmpty ? "Nothing is installed yet." : "No matches.").foregroundStyle(.secondary) }
        } else {
            Section {
                ForEach(installed, id: \.self) { app in
                    HStack(spacing: 14) {
                        HomeAppIconImage(app: app, isDark: false).frame(width: 52, height: 52).clipShape(.rect(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(app.displayName).font(.headline).lineLimit(1)
                            Text("\(app.version) · \(app.bundleIdentifier)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            signature(of: app)
                        }
                        Spacer(minLength: 0)
                        Button("Sign") { queue.resign([app]) }
                            .buttonStyle(.glass)
                            .disabled(store.active == nil || app.appInfo.dontSign)
                    }
                }
            } footer: {
                Text("Sign apps again after you change certificates. Their data stays. To remove an app or its data, press and hold it on the Home Screen or use Settings > App Manager.")
            }
        }
    }

    private func signature(of app: LCAppModel) -> some View {
        let (text, color): (String, Color) = app.appInfo.dontSign ? ("Set not to be signed", .secondary)
            : app.appInfo.signVerified ? ("Signed", .green) : ("Not signed yet", .orange)
        return Text(text).font(.caption.weight(.medium)).foregroundStyle(color)
    }
}

/// Everything known about one .ipa, and what can be done with it.
@available(iOS 26.0, *)
struct KIPADetail: View {
    let ipa: KIPA
    let showHomeScreen: () -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = KCertificateStore.shared
    @ObservedObject private var queue = KSignQueue.shared
    @ObservedObject private var shared = DataManager.shared.model
    @State private var certificate: UUID?

    var body: some View {
        let status = KIPALibrary.shared.status(of: ipa, among: shared.apps + shared.hiddenApps)
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 18) {
                        KIPAIcon(ipa: ipa, size: 84)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ipa.name).font(.title2.bold())
                            Text(status.label).font(.subheadline.weight(.medium)).foregroundStyle(status.color)
                        }
                    }
                    .padding(.vertical, 6)
                }
                if status == .encrypted {
                    Section { Label(KSignError.encrypted(ipa.name).localizedDescription, systemImage: "lock.fill").foregroundStyle(.red) }
                } else {
                    Section {
                        Picker("Certificate", selection: $certificate) {
                            Text("In use" + (store.active.map { ": \($0.name)" } ?? ": none")).tag(UUID?.none)
                            ForEach(store.certificates.filter(\.canSign)) { Text($0.name).tag(UUID?.some($0.id)) }
                        }
                        Button(action: install) {
                            Text(status == .notInstalled ? "Sign and Install" : "Sign and Replace").bold().frame(maxWidth: .infinity)
                        }
                        .disabled(store.active == nil && certificate == nil)
                    } footer: {
                        Text("Another certificate you pick here becomes the one in use, because the app engine signs and opens apps with one certificate at a time.")
                    }
                }
                Section("About") {
                    LabeledContent("Bundle ID", value: ipa.bundleID)
                    LabeledContent("Version", value: ipa.build.isEmpty || ipa.build == ipa.version ? ipa.version : "\(ipa.version) (\(ipa.build))")
                    if let minimum = ipa.minimumOS { LabeledContent("Needs", value: "iOS \(minimum) or later") }
                    LabeledContent("Size", value: ipa.size.formatted(.byteCount(style: .file)))
                    LabeledContent("App Store encryption", value: ipa.isEncrypted.map { $0 ? "Yes" : "No" } ?? "Couldn't check")
                    LabeledContent("Added", value: ipa.added.formatted(date: .abbreviated, time: .shortened))
                }
                .textSelection(.enabled)
                Section {
                    if status != .encrypted {
                        if !KV2Rules.isHost(ipa.bundleID, signedID: Bundle.main.bundleIdentifier) {
                            NavigationLink { KIPACopyEditor(ipa: ipa) } label: {
                                Label("Edit Name, Icon or Bundle ID", systemImage: "pencil.and.outline")
                            }
                        }
                        Button("Install on the iPad's Home Screen", systemImage: "apps.ipad") {
                            dismiss()
                            showHomeScreen()
                        }
                        NavigationLink { KEntitlementsPage(ipa: ipa).scrollContentBackground(.visible) } label: { Label("Entitlements", systemImage: "checkmark.shield") }
                    }
                    ShareLink(item: ipa.url) { Label("Open With SideStore or Share", systemImage: "square.and.arrow.up") }
                } footer: {
                    Text("The first signs it with your Apple Account and puts it outside Kestrel OS, under Kestrel Sign > Home Screen. There it needs a refresh every 7 days with a free account.")
                }
            }
            .navigationTitle("App Details")
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func install() {
        Task {
            if let id = certificate, let chosen = store.certificates.first(where: { $0.id == id }), id != store.activeID {
                try? await store.use(chosen)
            }
            queue.install([ipa])
            dismiss()
        }
    }
}

@available(iOS 26.0, *)
extension KSignCertificate {
    /// Whether it can be put in use on this copy of Kestrel OS.
    var canSign: Bool {
        switch state {
        case .ready, .expiring: true
        case .expired, .otherTeam: false
        }
    }
}
