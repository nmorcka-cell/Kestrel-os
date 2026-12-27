import SwiftUI

/// Kestrel Store: browse app sources in the common JSON source format (the one
/// SideStore and AltStore read), add your own, and install an app onto the
/// Home Screen with Kestrel's installer. Kestrel's own design.
struct KSourceFile: Decodable {
    struct App: Decodable, Identifiable, Hashable {
        struct Version: Decodable, Hashable {
            let version: String?
            let downloadURL: String?
            let size: Int?
            let localizedDescription: String?
        }
        let name: String
        let bundleIdentifier: String?
        let developerName: String?
        let subtitle: String?
        let localizedDescription: String?
        let iconURL: String?
        let tintColor: String?
        let version: String?
        let downloadURL: String?
        let size: Int?
        let versions: [Version]?

        var id: String { (bundleIdentifier ?? name) + (latestVersion ?? "") }
        var latestURL: URL? { URL(string: versions?.first?.downloadURL ?? downloadURL ?? "") }
        var latestVersion: String? { versions?.first?.version ?? version }
        var latestSize: Int? { versions?.first?.size ?? size }
    }
    let name: String?
    let apps: [App]?
}

struct KSource: Identifiable, Hashable {
    let url: String
    var name: String
    var apps: [KSourceFile.App]
    var problem: String?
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

    func reload() async {
        loading = true
        defer { loading = false }
        var result: [KSource] = []
        for url in urls {
            result.append(await fetch(url))
        }
        sources = result
    }

    private func fetch(_ address: String) async -> KSource {
        guard let url = URL(string: address) else { return KSource(url: address, name: address, apps: [], problem: "Not a web address.") }
        do {
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            if let code = (response as? HTTPURLResponse)?.statusCode, code != 200 {
                return KSource(url: address, name: address, apps: [], problem: "The source answered with error \(code).")
            }
            let file = try JSONDecoder().decode(KSourceFile.self, from: data)
            return KSource(url: address, name: file.name ?? url.host ?? address, apps: file.apps ?? [])
        } catch {
            return KSource(url: address, name: url.host ?? address, apps: [], problem: "Couldn't read this source: \(error.localizedDescription)")
        }
    }

    func add(_ address: String) async {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.hasPrefix("http") { text = "https://" + text }
        guard !urls.contains(text) else { message = "That source is already added."; return }
        let source = await fetch(text)
        if let problem = source.problem {
            fail("STORE-SOURCE", problem)
            return
        }
        urls.append(text)
        sources.append(source)
        message = "Added \(source.name) with \(source.apps.count) apps."
    }

    func remove(_ source: KSource) {
        urls.removeAll { $0 == source.url }
        sources.removeAll { $0.url == source.url }
    }

    /// Shows an error and tells the Troubleshooter.
    private func fail(_ code: String, _ text: String, app: KSourceFile.App? = nil) {
        message = text
        KTrouble.report(.store, code: code, message: text, app: app?.name, doing: app.map { "Getting \($0.name) in Kestrel Store" } ?? "Adding a source in Kestrel Store")
    }

    /// Downloads the app's .ipa and hands it to Kestrel's installer, which
    /// puts it on the Home Screen.
    func install(_ app: KSourceFile.App) async {
        guard let url = app.latestURL, url.scheme == "https" || url.scheme == "http" else {
            fail("STORE-NO-LINK", "This app has no download link.", app: app)
            return
        }
        downloading = app.id
        defer { downloading = nil }
        do {
            let (temp, response) = try await URLSession.shared.download(from: url)
            if let code = (response as? HTTPURLResponse)?.statusCode, code != 200 {
                fail("STORE-HTTP", "The download failed with error \(code).", app: app)
                return
            }
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("KestrelStore", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let safe = app.name.replacingOccurrences(of: "/", with: "-")
            let target = folder.appendingPathComponent("\(safe).ipa")
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: temp, to: target)
            // An .ipa is a zip, so it starts with "PK". A source that sends an
            // error page instead would otherwise fail later with no reason.
            let handle = try FileHandle(forReadingFrom: target)
            let head = try handle.read(upToCount: 2) ?? Data()
            try? handle.close()
            guard head == Data([0x50, 0x4B]) else {
                try? FileManager.default.removeItem(at: target)
                fail("STORE-NOT-IPA", "\(app.name) didn't download as an app. The source's link may be broken or need a sign-in.", app: app)
                return
            }
            if #available(iOS 26.0, *), let installer = KestrelBridge.shared.installIPAs {
                installer([target])
                message = "Installing \(app.name). It appears on your Home Screen when it's done."
            } else {
                message = "Kestrel's installer isn't ready. Open the Home Screen once and try again."
            }
        } catch {
            fail("STORE-DOWNLOAD", "Download failed: \(error.localizedDescription)", app: app)
        }
    }
}

@available(iOS 26.0, *)
struct KStoreApp: View {
    @StateObject private var store = KStoreModel()
    @State private var search = ""
    @State private var adding = false
    @State private var newSource = ""

    private var allApps: [(KSource, KSourceFile.App)] {
        store.sources.flatMap { source in source.apps.map { (source, $0) } }
            .filter { search.isEmpty || $0.1.name.localizedCaseInsensitiveContains(search) || ($0.1.developerName ?? "").localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if store.loading && store.sources.isEmpty {
                        ProgressView("Loading sources…").frame(maxWidth: .infinity).padding(.top, 60)
                    }
                    if let featured = allApps.first, search.isEmpty {
                        KStoreFeatured(app: featured.1, source: featured.0.name, store: store)
                    }
                    ForEach(store.sources) { source in
                        let apps = source.apps.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
                        if !apps.isEmpty || source.problem != nil {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(source.name).font(.title2.weight(.bold))
                                    if source.url == KStoreModel.builtIn {
                                        Text("Built-in").font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 3)
                                            .background(.tint.opacity(0.2), in: Capsule())
                                    }
                                    Spacer()
                                    Menu {
                                        Button("Remove Source", systemImage: "trash", role: .destructive) { store.remove(source) }
                                    } label: { Image(systemName: "ellipsis.circle").font(.title3) }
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
                    Text("Kestrel Store shows what each source lists. Kestrel doesn't check the apps in sources you add, so only add sources you trust.")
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
                Text("Paste the link of an app source (the kind SideStore and AltStore use).")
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
        AsyncImage(url: URL(string: url ?? "")) { phase in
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

    var body: some View {
        Button {
            Task { await store.install(app) }
        } label: {
            if store.downloading == app.id {
                ProgressView().frame(width: 64)
            } else {
                Text("Get").font(.subheadline.weight(.bold)).frame(width: 64, height: 32)
            }
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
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

    var body: some View {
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
                    if let text = app.localizedDescription {
                        Text(text).font(.body)
                    }
                    if let notes = app.versions?.first?.localizedDescription, !notes.isEmpty {
                        Text("What's New").font(.title3.weight(.semibold))
                        Text(notes).foregroundStyle(.secondary)
                    }
                }
                .padding(24)
            }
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
