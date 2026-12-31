// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI

struct KSource: Identifiable, Hashable {
    let url: String
    var name: String
    var apps: [KSourceFile.App]
    var problem: String?
    var skipped = 0
    var id: String { url }
}

@MainActor
final class KStoreModel: ObservableObject {
    static let builtIn = "https://apps.altstore.io"
    @Published var sources: [KSource] = []
    @Published var loading = false
    @Published var downloading: String?
    @Published var message: String?

    var urls: [String] {
        get { UserDefaults.standard.stringArray(forKey: "store.sources") ?? [Self.builtIn] }
        set { UserDefaults.standard.set(newValue, forKey: "store.sources") }
    }

    private var reloadID = UUID()
    private var pending = Set<String>()

    func reload() async {
        let ticket = UUID()
        reloadID = ticket
        loading = true
        let addresses = urls
        var result: [KSource] = []
        for address in addresses {
            let row = await fetch(address)
            guard ticket == reloadID else { return }
            if urls.contains(address) { result.append(row) }
        }
        let added = sources.filter { !addresses.contains($0.url) && urls.contains($0.url) }
        sources = result.filter { urls.contains($0.url) } + added
        loading = false
    }

    private func fetch(_ address: String) async -> KSource {
        guard let url = KRepositoryURL.source(address) else {
            return KSource(url: address, name: address, apps: [], problem: "Use an HTTPS source address.")
        }
        do {
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let response = response as? HTTPURLResponse, response.statusCode == 200,
                  let final = KRepositoryURL.resolve(response.url?.absoluteString) else {
                throw KStoreDownload.Problem("The server didn't return a source over HTTPS.")
            }
            let file = try await Task.detached(priority: .userInitiated) {
                try KSourceFile(data: data, base: final)
            }.value
            guard !file.apps.isEmpty else { throw KStoreDownload.Problem("No apps with usable HTTPS downloads were found.") }
            return KSource(url: address, name: file.name, apps: file.apps, skipped: file.skipped)
        } catch {
            return KSource(url: address, name: url.host ?? address, apps: [], problem: error.localizedDescription)
        }
    }

    func add(_ address: String) async {
        guard let sourceURL = KRepositoryURL.source(address) else {
            message = "Enter an HTTPS JSON source or an AltStore or SideStore source link."
            return
        }
        let text = sourceURL.absoluteString
        guard !urls.contains(where: { KRepositoryURL.source($0) == sourceURL }),
              pending.insert(text).inserted else { message = "This source is already in your list."; return }
        defer { pending.remove(text) }
        let source = await fetch(text)
        if let problem = source.problem { message = problem; return }
        urls.append(text)
        sources.append(source)
        message = "Added \(source.name) with \(source.apps.count) apps."
    }

    func remove(_ source: KSource) {
        urls.removeAll { $0 == source.url }
        sources.removeAll { $0.url == source.url }
    }

    @available(iOS 26.0, *)
    func install(_ app: KSourceFile.App) async {
        guard downloading == nil, let url = app.latestURL else { return }
        guard let installer = KestrelBridge.shared.installIPAs else {
            message = "Open Kestrel’s Home Screen first, then try again."
            return
        }
        downloading = app.id
        defer { downloading = nil }
        do {
            let (temp, response) = try await URLSession.shared.download(from: url)
            defer { try? FileManager.default.removeItem(at: temp) }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  KRepositoryURL.resolve(response.url?.absoluteString) != nil else {
                throw KStoreDownload.Problem("The server didn't return an IPA over HTTPS.")
            }
            let target = try await Task.detached(priority: .userInitiated) {
                try KStoreDownload.verified(temp, for: app)
            }.value
            installer([target])
            message = "\(app.name) was sent to Kestrel’s installer. Check the Home Screen for progress or a replacement prompt."
        } catch { message = error.localizedDescription }
    }

}

@available(iOS 26.0, *)
struct KStoreApp: View {
    @StateObject private var store = KStoreModel()
    @State private var search = ""
    @ObservedObject private var library = DataManager.shared.model
    @State private var updatesOnly = false

    private func include(_ app: KSourceFile.App) -> Bool {
        guard app.matches(search) else { return false }
        guard updatesOnly else { return true }
        guard let bundle = app.bundleIdentifier, let release = app.latestVersion else { return false }
        return library.apps.contains {
            $0.bundleIdentifier.caseInsensitiveCompare(bundle) == .orderedSame &&
            release.compare($0.version, options: .numeric) == .orderedDescending
        }
    }
    @State private var adding = false
    @State private var newSource = ""

    private var allApps: [(KSource, KSourceFile.App)] {
        store.sources.flatMap { source in source.apps.map { (source, $0) } }
            .filter { include($0.1) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if store.loading && store.sources.isEmpty {
                        ProgressView("Loading sources…").frame(maxWidth: .infinity).padding(.top, 60)
                    }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("Inside Kestrel", systemImage: "square.grid.2x2.fill").font(.headline)
                            Text("\(store.sources.count) sources · \(allApps.count) results").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("Show", selection: $updatesOnly) {
                            Text("All").tag(false)
                            Text("Updates").tag(true)
                        }.pickerStyle(.segmented).frame(maxWidth: 190)
                    }
                    .padding(14)
                    .kestrelGlass(RoundedRectangle(cornerRadius: 24))
                    if allApps.isEmpty && !store.loading && store.sources.allSatisfy({ $0.problem == nil }) {
                        ContentUnavailableView {
                            Label(updatesOnly ? "No updates found" : "No matching apps", systemImage: "square.stack.3d.up")
                        } description: {
                            Text("Search by name, developer or bundle ID, or add an AltStore or SideStore source.")
                        } actions: {
                            Button("Add Source") { adding = true }.buttonStyle(.glass)
                        }
                    }
                    if let featured = allApps.first, search.isEmpty, !updatesOnly {
                        KStoreFeatured(app: featured.1, source: featured.0.name, store: store)
                    }
                    ForEach(store.sources) { source in
                        let apps = source.apps.filter { include($0) }
                        if !apps.isEmpty || source.problem != nil || (search.isEmpty && !updatesOnly) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(source.name).font(.title2.weight(.bold))
                                    if source.url == KStoreModel.builtIn {
                                        Text("Built-in").font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 3)
                                            .background(.tint.opacity(0.2), in: Capsule())
                                    }
                                    Spacer()
                                    Menu {
                                        Button("Copy Source Link", systemImage: "link") { UIPasteboard.general.string = source.url }
                                        Button("Remove Source", systemImage: "trash", role: .destructive) { store.remove(source) }
                                    } label: { Image(systemName: "ellipsis.circle").font(.title3) }
                                }
                                if source.skipped > 0 {
                                    Text("\(source.skipped) duplicate or unavailable entries skipped.").font(.caption).foregroundStyle(.secondary)
                                }
                                if let problem = source.problem {
                                    Text(problem).font(.footnote).foregroundStyle(.secondary)
                                }
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                                    ForEach(apps) { app in
                                        KStoreRow(app: app, store: store)
                                    }
                                }
                            }
                        }
                    }
                    Text("A matching checksum verifies a download against its source. It cannot tell you whether the app is safe. Only add sources you trust.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(20)
            }
            .navigationTitle("Kestrel Store")
            .kPage()
            .searchable(text: $search, prompt: "Apps and developers")
            .refreshable { await store.reload() }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = true } label: { Label("Add Source", systemImage: "plus") }
                }
            }
            .alert("Add a Source", isPresented: $adding) {
                TextField("https://example.com/apps.json", text: $newSource)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                Button("Cancel", role: .cancel) { newSource = "" }
                Button("Add") {
                    let text = newSource
                    newSource = ""
                    Task { await store.add(text) }
                }
            } message: {
                Text("Paste an HTTPS repo address or a SideStore or AltStore source link. Apps from this store install inside Kestrel.")
            }
            .alert(store.message ?? "", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
                Button("OK", role: .cancel) {}
            }
            .task { if store.sources.isEmpty { await store.reload() } }
        }
    }
}

@available(iOS 26.0, *)
struct KStoreIcon: View {
    let url: String?
    let size: CGFloat

    var body: some View {
        AsyncImage(url: KRepositoryURL.resolve(url)) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                ZStack {
                    Color.secondary.opacity(0.2)
                    Image(systemName: "app.dashed").foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous))
    }
}

@available(iOS 26.0, *)
struct KStoreGetButton: View {
    let app: KSourceFile.App
    @ObservedObject var store: KStoreModel
    @State private var confirm = false

    var body: some View {
        Button {
            confirm = true
        } label: {
            if store.downloading == app.id {
                ProgressView().frame(width: 64)
            } else {
                Text("Get").font(.subheadline.weight(.bold)).frame(width: 64, height: 32)
            }
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .alert("Install in Kestrel?", isPresented: $confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Install") { Task { await store.install(app) } }
        } message: {
            Text("\(app.name) · \(app.latestVersion ?? "Current")\n\(app.sourceName) · \(app.chosen.downloadURL.host ?? "")\n\nOnly install apps you trust. Guests share Kestrel’s storage permissions.")
        }
        .disabled(store.downloading != nil || app.latestURL == nil)
    }
}

@available(iOS 26.0, *)
struct KStoreRow: View {
    let app: KSourceFile.App
    @ObservedObject var store: KStoreModel
    @State private var showing = false

    var body: some View {
        HStack(spacing: 12) {
            KStoreIcon(url: app.iconURL, size: 58)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name).font(.headline).lineLimit(1)
                Text(app.subtitle ?? app.developerName ?? "").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                if let v = app.latestVersion { Text("Version \(v)").font(.caption).foregroundStyle(.tertiary) }
            }
            Spacer()
            KStoreGetButton(app: app, store: store)
        }
        .kCard(radius: 24, padding: 14)
        .onTapGesture { showing = true }
        .sheet(isPresented: $showing) { KStoreDetail(app: app, store: store) }
    }
}

@available(iOS 26.0, *)
struct KStoreFeatured: View {
    let app: KSourceFile.App
    let source: String
    @ObservedObject var store: KStoreModel

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            let color = Color(hex: app.tintColor) ?? .blue
            MeshGradient(width: 3, height: 2, points: [[0, 0], [0.6, 0], [1, 0], [0, 1], [0.4, 1], [1, 1]],
                         colors: [color.mix(with: .black, by: 0.25), color.mix(with: .black, by: 0.1), color.mix(with: .white, by: 0.12),
                                  color.mix(with: .black, by: 0.72), color.mix(with: .black, by: 0.6), color.mix(with: .black, by: 0.4)])
            HStack(spacing: 16) {
                KStoreIcon(url: app.iconURL, size: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Featured from \(source)").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
                    Text(app.name).font(.largeTitle.weight(.bold)).foregroundStyle(.white)
                    Text(app.subtitle ?? app.developerName ?? "").foregroundStyle(.white.opacity(0.85)).lineLimit(2)
                }
                Spacer()
                KStoreGetButton(app: app, store: store)
            }
            .padding(24)
        }
        .frame(height: 200)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

@available(iOS 26.0, *)
struct KStoreDetail: View {
    let app: KSourceFile.App
    @ObservedObject var store: KStoreModel
    @Environment(\.dismiss) private var dismiss
    @State private var selected = 0
    private var selection: KSourceFile.App {
        var candidate = app
        if candidate.versions.indices.contains(selected) { candidate.index = selected }
        return candidate
    }

    var body: some View {
        let app = selection
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 16) {
                        KStoreIcon(url: app.iconURL, size: 110)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(app.name).font(.title.weight(.bold))
                            Text(app.developerName ?? "").foregroundStyle(.secondary)
                            KStoreGetButton(app: app, store: store)
                        }
                    }
                    HStack(spacing: 24) {
                        if let v = app.latestVersion { info("Version", v) }
                        if let size = app.latestSize { info("Size", ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)) }
                        if let id = app.bundleIdentifier { info("Bundle ID", id) }
                    }
                    if app.versions.count > 1 {
                        Picker("Version to install", selection: $selected) {
                            ForEach(app.versions.indices, id: \.self) { index in
                                Text(app.versions[index].version ?? "Build \(index + 1)").tag(index)
                            }
                        }
                    }
                    Label(app.chosen.sha256 == nil ? "No checksum supplied" : "SHA-256 checked on download",
                          systemImage: app.chosen.sha256 == nil ? "info.circle" : "checkmark.shield")
                        .font(.footnote).foregroundStyle(.secondary)
                    if let text = app.localizedDescription {
                        Text(text).font(.body)
                    }
                    if let notes = app.chosen.localizedDescription, !notes.isEmpty {
                        Text("What's New").font(.title3.weight(.semibold))
                        Text(notes).foregroundStyle(.secondary)
                    }
                }
                .padding(24)
            }
            .onChange(of: store.downloading) { _, next in if next == app.id { dismiss() } }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func info(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold)).lineLimit(1)
        }
    }
}

extension Color {
    /// A color from "#RRGGBB" or "RRGGBB", or nil.
    init?(hex: String?) {
        guard var text = hex?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
