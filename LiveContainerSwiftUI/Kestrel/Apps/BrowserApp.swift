import SwiftUI
import WebKit
import AVFoundation
import Combine

@available(iOS 26.0, *)
enum KBrowserSearch {
    static let engines: [(String, String)] = [
        ("DuckDuckGo", "https://duckduckgo.com/?q="),
        ("Google", "https://www.google.com/search?q="),
        ("Bing", "https://www.bing.com/search?q="),
        ("Ecosia", "https://www.ecosia.org/search?q=")
    ]

    static func url(for query: String) -> String {
        let index = UserDefaults.standard.integer(forKey: SettingsKey.searchEngine)
        let base = engines[min(max(index, 0), engines.count - 1)].1
        return base + (query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query)
    }

    /// Turns what was typed into an address: a URL if it looks like one,
    /// otherwise a search.
    static func address(for text: String) -> URL? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return nil }
        if t.hasPrefix("http://") || t.hasPrefix("https://") || t.hasPrefix("file://") { return URL(string: t) }
        if t.contains("."), !t.contains(" ") { return URL(string: "https://" + t) }
        return URL(string: url(for: t))
    }
}

/// One browser tab.
@available(iOS 26.0, *)
@MainActor
final class KTab: NSObject, ObservableObject, Identifiable, WKNavigationDelegate, WKUIDelegate {
    let id = UUID()
    let web: WKWebView
    @Published var title = "New Tab"
    @Published var address = ""
    @Published var progress = 0.0
    @Published var canGoBack = false
    @Published var canGoForward = false
    private var bag: Set<AnyCancellable> = []

    init(privateMode: Bool) {
        let config = WKWebViewConfiguration()
        if privateMode { config.websiteDataStore = .nonPersistent() }
        config.allowsInlineMediaPlayback = true
        web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        web.allowsLinkPreview = true
        super.init()
        web.navigationDelegate = self
        web.uiDelegate = self
        web.publisher(for: \.title).sink { [weak self] in self?.title = ($0?.isEmpty ?? true) ? "New Tab" : $0! }.store(in: &bag)
        web.publisher(for: \.url).sink { [weak self] in self?.address = $0?.absoluteString ?? "" }.store(in: &bag)
        web.publisher(for: \.estimatedProgress).sink { [weak self] in self?.progress = $0 }.store(in: &bag)
        web.publisher(for: \.canGoBack).sink { [weak self] in self?.canGoBack = $0 }.store(in: &bag)
        web.publisher(for: \.canGoForward).sink { [weak self] in self?.canGoForward = $0 }.store(in: &bag)
    }

    func load(_ text: String) {
        guard let url = KBrowserSearch.address(for: text) else { return }
        if url.isFileURL {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            web.load(URLRequest(url: url))
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let url = webView.url?.absoluteString, !url.isEmpty {
            KBrowserHistory.add(title: webView.title ?? url, url: url)
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // Links meant for a new window open in this tab.
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }
}

@available(iOS 26.0, *)
struct KBookmark: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var url: String
}

@available(iOS 26.0, *)
enum KBrowserHistory {
    static func add(title: String, url: String) {
        var list = load()
        list.removeAll { $0.url == url }
        list.insert(KBookmark(title: title, url: url), at: 0)
        KStore.save(Array(list.prefix(200)), to: "browser-history.json")
    }

    static func load() -> [KBookmark] { KStore.load([KBookmark].self, from: "browser-history.json") ?? [] }
    static func clear() { KStore.save([KBookmark](), to: "browser-history.json") }
}

@available(iOS 26.0, *)
struct KWebView: UIViewRepresentable {
    let web: WKWebView
    func makeUIView(context: Context) -> WKWebView { web }
    func updateUIView(_ view: WKWebView, context: Context) {}
}

/// Glide, Kestrel's web browser: floating glass address bar, tabs, private
/// tabs, bookmarks, history and a reader that reads pages aloud.
@available(iOS 26.0, *)
struct KBrowserApp: View {
    @Environment(\.kPayload) private var payload
    @State private var tabs: [KTab] = []
    @State private var current: UUID?
    @State private var typed = ""
    @State private var showTabs = false
    @State private var showBookmarks = false
    @State private var privateMode = false
    @State private var reader: String?
    @State private var bookmarks: [KBookmark] = KStore.load([KBookmark].self, from: "bookmarks.json") ?? []
    @FocusState private var editing: Bool

    private var tab: KTab? { tabs.first { $0.id == current } }

    var body: some View {
        ZStack(alignment: .bottom) {
            if let tab {
                KTabView(tab: tab)
            }
            if tab?.address.isEmpty ?? true {
                startPage
            }
            addressBar
        }
        .onAppear {
            if tabs.isEmpty {
                newTab()
                if let payload { tab?.load(payload) }
            }
        }
        .sheet(isPresented: $showTabs) { tabGrid }
        .sheet(isPresented: $showBookmarks) { bookmarkList }
        .sheet(item: Binding(get: { reader.map { KReaderText(text: $0) } }, set: { reader = $0?.text })) { item in
            KReaderView(text: item.text, title: tab?.title ?? "")
        }
    }

    private var startPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(privateMode ? "Private Browsing" : "Start Page").font(.largeTitle.bold())
                if privateMode {
                    Text("Glide won't remember the pages you visit, your search history or what you fill in, after you close these tabs.")
                        .foregroundStyle(.secondary)
                }
                Text("Favorites").font(.title3.bold())
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 16)], spacing: 16) {
                    ForEach(bookmarks) { mark in
                        Button { tab?.load(mark.url) } label: {
                            VStack {
                                Text(String(mark.title.prefix(1)).uppercased())
                                    .font(.title.bold())
                                    .frame(width: 64, height: 64)
                                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.accentColor.opacity(0.2)))
                                Text(mark.title).font(.caption).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                if bookmarks.isEmpty {
                    Text("Bookmarks you add show here.").foregroundStyle(.secondary)
                }
            }
            .padding(30)
            .padding(.bottom, 100)
        }
        .background(Color(.systemBackground))
    }

    private var addressBar: some View {
        VStack(spacing: 6) {
            if let tab, tab.progress > 0, tab.progress < 1 {
                ProgressView(value: tab.progress).padding(.horizontal, 30)
            }
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    Button { tab?.web.goBack() } label: { Image(systemName: "chevron.left").frame(width: 34, height: 34) }
                        .disabled(!(tab?.canGoBack ?? false))
                        .buttonStyle(.glass)
                    HStack {
                        Image(systemName: privateMode ? "hand.raised.fill" : "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Search or enter website", text: $typed)
                            .focused($editing)
                            .keyboardType(.webSearch)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.go)
                            .onSubmit { tab?.load(typed); editing = false }
                        if tab?.progress ?? 1 < 1 {
                            Button { tab?.web.stopLoading() } label: { Image(systemName: "xmark") }
                        } else {
                            Button { tab?.web.reload() } label: { Image(systemName: "arrow.clockwise") }
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .kestrelGlass(Capsule(), interactive: true)
                    Menu {
                        Button("New Tab", systemImage: "plus.square.on.square") { newTab() }
                        Button(privateMode ? "Leave Private Browsing" : "Private Browsing", systemImage: "hand.raised") {
                            privateMode.toggle()
                            tabs = []
                            newTab()
                        }
                        Button("Add Bookmark", systemImage: "book") { addBookmark() }
                        Button("Bookmarks & History", systemImage: "book.pages") { showBookmarks = true }
                        Button("Reader & Read Aloud", systemImage: "doc.plaintext") { openReader() }
                        if let url = tab?.web.url {
                            ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
                        }
                    } label: {
                        Image(systemName: "ellipsis").frame(width: 34, height: 34)
                    }
                    .buttonStyle(.glass)
                    Button { showTabs = true } label: {
                        Image(systemName: "square.on.square").frame(width: 34, height: 34)
                            .overlay(Text("\(tabs.count)").font(.system(size: 10, weight: .bold)))
                    }
                    .buttonStyle(.glass)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
        .onChange(of: tab?.address ?? "") { _, value in
            if !editing { typed = value }
        }
    }

    private var tabGrid: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 16)], spacing: 16) {
                    ForEach(tabs) { item in
                        KTabCard(tab: item, selected: item.id == current) {
                            current = item.id
                            showTabs = false
                        } close: {
                            tabs.removeAll { $0.id == item.id }
                            if tabs.isEmpty { newTab() }
                            if current == item.id { current = tabs.last?.id }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle(privateMode ? "Private Tabs" : "Tabs")
            .kPage()
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New Tab", systemImage: "plus") { newTab(); showTabs = false }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { showTabs = false } }
            }
        }
    }

    private var bookmarkList: some View {
        NavigationStack {
            List {
                Section("Bookmarks") {
                    ForEach(bookmarks) { mark in
                        Button(mark.title) { tab?.load(mark.url); showBookmarks = false }
                    }
                    .onDelete { bookmarks.remove(atOffsets: $0); KStore.save(bookmarks, to: "bookmarks.json") }
                }
                Section("History") {
                    ForEach(KBrowserHistory.load().prefix(60)) { item in
                        Button { tab?.load(item.url); showBookmarks = false } label: {
                            VStack(alignment: .leading) {
                                Text(item.title).lineLimit(1)
                                Text(item.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                    }
                    Button("Clear History", role: .destructive) { KBrowserHistory.clear() }
                }
            }
            .navigationTitle("Bookmarks")
            .kPage()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showBookmarks = false } } }
        }
    }

    private func newTab() {
        let t = KTab(privateMode: privateMode)
        tabs.append(t)
        current = t.id
        typed = ""
    }

    private func addBookmark() {
        guard let tab, let url = tab.web.url?.absoluteString else { return }
        bookmarks.append(KBookmark(title: tab.title, url: url))
        KStore.save(bookmarks, to: "bookmarks.json")
    }

    private func openReader() {
        tab?.web.evaluateJavaScript("document.body.innerText") { result, _ in
            if let text = result as? String {
                reader = text
            }
        }
    }
}

@available(iOS 26.0, *)
private struct KTabView: View {
    @ObservedObject var tab: KTab
    var body: some View {
        KWebView(web: tab.web).id(tab.id).ignoresSafeArea(edges: .bottom)
    }
}

@available(iOS 26.0, *)
private struct KTabCard: View {
    @ObservedObject var tab: KTab
    let selected: Bool
    let open: () -> Void
    let close: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.secondary.opacity(0.15))
                    .frame(height: 130)
                    .overlay(Image(systemName: "globe").font(.largeTitle).foregroundStyle(.secondary))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.accentColor, lineWidth: selected ? 3 : 0))
                Text(tab.title).font(.subheadline.weight(.semibold)).lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Button(action: close) { Image(systemName: "xmark.circle.fill").font(.title2) }
                .buttonStyle(.plain)
                .padding(6)
        }
    }
}

@available(iOS 26.0, *)
struct KReaderText: Identifiable {
    let text: String
    var id: Int { text.hashValue }
}

/// A clean, large-type reading view with read aloud, like the reading
/// mode of iOS 26's Accessibility Reader.
@available(iOS 26.0, *)
struct KReaderView: View {
    let text: String
    let title: String
    @Environment(\.dismiss) private var dismiss
    @State private var size: CGFloat = 22
    @State private var speaker = AVSpeechSynthesizer()
    @State private var speaking = false
    @State private var sepia = false

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text)
                    .font(.system(size: size, design: .serif))
                    .lineSpacing(size * 0.4)
                    .frame(maxWidth: 720, alignment: .leading)
                    .padding(30)
                    .frame(maxWidth: .infinity)
            }
            .background(sepia ? Color(red: 0.97, green: 0.93, blue: 0.84) : Color(.systemBackground))
            .foregroundStyle(sepia ? Color(red: 0.25, green: 0.2, blue: 0.12) : .primary)
            .navigationTitle(title)
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Smaller", systemImage: "textformat.size.smaller") { size = max(14, size - 2) }
                    Button("Larger", systemImage: "textformat.size.larger") { size = min(44, size + 2) }
                    Button("Sepia", systemImage: "circle.lefthalf.filled") { sepia.toggle() }
                    Button(speaking ? "Stop" : "Read Aloud", systemImage: speaking ? "stop.fill" : "speaker.wave.2.fill") {
                        if speaking {
                            speaker.stopSpeaking(at: .immediate)
                        } else {
                            speaker.speak(AVSpeechUtterance(string: text))
                        }
                        speaking.toggle()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { speaker.stopSpeaking(at: .immediate); dismiss() }
                }
            }
        }
    }
}
