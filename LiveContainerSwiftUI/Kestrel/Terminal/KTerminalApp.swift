import SwiftUI
import UniformTypeIdentifiers

/// Terminal: tabs of Alpine Linux, with themes, saved commands, servers and
/// one-tap software.
@available(iOS 26.0, *)
struct KTerminalApp: View {
    @ObservedObject private var terminals = KTerminals.shared
    @ObservedObject private var linux = KLinux.shared
    @AppStorage(KTerminalPrefs.theme) private var themeID = "night"
    @State private var page: Page?

    enum Page: String, Identifiable {
        case software, snippets, servers, settings, about
        var id: String { rawValue }
    }

    private var theme: KTerminalTheme { .named(themeID) }
    private var background: Color { KTerminalTheme.color(theme.background) }

    var body: some View {
        VStack(spacing: 0) {
            bar
            ZStack {
                background
                if let tab = terminals.current {
                    KTerminalTabView(tab: tab, theme: theme)
                        .id(tab.id)
                } else {
                    welcome
                }
            }
        }
        .background(background)
        .environment(\.colorScheme, theme.id == "paper" ? .light : .dark)
        .sheet(item: $page) { page in
            NavigationStack {
                switch page {
                case .software: KTerminalSoftwarePage()
                case .snippets: KTerminalSnippetsPage()
                case .servers: KTerminalServersPage()
                case .settings: KTerminalSettingsPage()
                case .about: KTerminalAboutPage()
                }
            }
        }
        .onAppear {
            linux.refresh()
            if terminals.tabs.isEmpty, linux.state == .ready || linux.state == .running { terminals.open() }
        }
    }

    // MARK: Tabs

    private var bar: some View {
        HStack(spacing: 8) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(terminals.tabs) { tab in
                            KTerminalTabButton(tab: tab, isSelected: tab.id == terminals.current?.id)
                                .id(tab.id)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .scrollIndicators(.hidden)
                .onChange(of: terminals.selected) { _, id in
                    withAnimation(.snappy) { proxy.scrollTo(id) }
                }
            }
            Button("New Tab", systemImage: "plus") { terminals.open() }
                .labelStyle(.iconOnly)
                .keyboardShortcut("t", modifiers: .command)
                .disabled(isBusy)
            Menu("More", systemImage: "ellipsis.circle") {
                Button("Software", systemImage: "shippingbox") { page = .software }
                Button("Saved Commands", systemImage: "text.badge.star") { page = .snippets }
                Button("Servers", systemImage: "server.rack") { page = .servers }
                Divider()
                Button("Settings", systemImage: "gearshape") { page = .settings }
                Button("What Terminal Can Do", systemImage: "questionmark.circle") { page = .about }
                if let tab = terminals.current {
                    Divider()
                    Button("Close Tab", systemImage: "xmark", role: .destructive) { terminals.close(tab) }
                        .keyboardShortcut("w", modifiers: .command)
                }
            }
            .labelStyle(.iconOnly)
        }
        .font(.body.weight(.medium))
        .padding(.horizontal, 12)
        .background(.ultraThinMaterial)
    }

    private var isBusy: Bool {
        if case .working = linux.state { return true }
        return false
    }

    // MARK: Before the first start

    private var welcome: some View {
        ScrollView {
            VStack(spacing: 18) {
                KSymbolTile(symbol: "terminal.fill", color: .green, size: 72)
                Text("Alpine Linux").font(.largeTitle.bold())
                switch linux.state {
                case .working(let text, let fraction):
                    Text(text).foregroundStyle(.secondary)
                    if let fraction { ProgressView(value: min(1, max(0, fraction))).frame(maxWidth: 260) } else { ProgressView() }
                case .failed(let reason):
                    Text(reason).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button("Try Again") { terminals.open() }.buttonStyle(.glassProminent)
                case .stopped:
                    Text("Linux was shut down. Close Kestrel OS and open it again to start it.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                default:
                    Text("A real Linux command line inside Kestrel OS. Install software with apk, write and run code, and work on your Kestrel Files.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button(linux.state == .missing ? "Set Up Linux" : "Open a Shell") { terminals.open() }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                    Text("It isn't a jailbreak. It runs on an emulator, so heavy work is slower than on a computer.")
                        .font(.footnote).foregroundStyle(.tertiary).multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: 440)
            .padding(32)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center)
    }
}

@available(iOS 26.0, *)
private struct KTerminalTabButton: View {
    @ObservedObject var tab: KTerminalTab
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(dot).frame(width: 7, height: 7)
            Text(tab.title).lineLimit(1).font(.subheadline.weight(isSelected ? .semibold : .regular))
            Button("Close \(tab.title)", systemImage: "xmark") { KTerminals.shared.close(tab) }
                .labelStyle(.iconOnly)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .contentShape(.circle)
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 4)
        .background(.primary.opacity(isSelected ? 0.16 : 0.05), in: .capsule)
        .contentShape(.capsule)
        .onTapGesture { KTerminals.shared.selected = tab.id }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .buttonStyle(.plain)
    }

    private var dot: Color {
        switch tab.status {
        case .starting: .yellow
        case .running: .green
        case .ended(let code): code == 0 ? .gray : .orange
        case .failed: .red
        }
    }
}

@available(iOS 26.0, *)
private struct KTerminalTabView: View {
    @ObservedObject var tab: KTerminalTab
    @ObservedObject private var linux = KLinux.shared
    let theme: KTerminalTheme

    var body: some View {
        ZStack {
            KTerminalHost(tab: tab)
                .padding(.horizontal, 6)
                .padding(.top, 4)
                .opacity(tab.status == .starting ? 0 : 1)
            switch tab.status {
            case .starting:
                VStack(spacing: 12) {
                    if case .working(let text, let fraction) = linux.state {
                        Text(text)
                        if let fraction { ProgressView(value: min(1, max(0, fraction))).frame(maxWidth: 260) } else { ProgressView() }
                    } else {
                        ProgressView()
                    }
                }
                .foregroundStyle(.secondary)
            case .failed(let reason):
                ContentUnavailableView {
                    Label("Couldn't Start", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(reason)
                } actions: {
                    Button("Try Again") { Task { await tab.start() } }.buttonStyle(.glassProminent)
                }
            case .running, .ended:
                EmptyView()
            }
        }
        .overlay(alignment: .bottom) {
            if case .ended = tab.status {
                HStack {
                    Button("New Shell") {
                        KTerminals.shared.close(tab)
                        KTerminals.shared.open()
                    }
                    .buttonStyle(.glassProminent)
                    Button("Close Tab") { KTerminals.shared.close(tab) }.buttonStyle(.glass)
                }
                .padding(.bottom, 20)
            }
        }
    }
}

/// Puts the tab's terminal on screen. The view belongs to the tab, so it keeps
/// its text while other tabs show.
@available(iOS 26.0, *)
private struct KTerminalHost: UIViewRepresentable {
    let tab: KTerminalTab

    func makeUIView(context: Context) -> UIView {
        let box = UIView()
        box.clipsToBounds = true
        place(in: box)
        return box
    }

    func updateUIView(_ box: UIView, context: Context) {
        if tab.screen.view.superview !== box { place(in: box) }
    }

    private func place(in box: UIView) {
        let view = tab.screen.view
        view.removeFromSuperview()
        view.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            view.topAnchor.constraint(equalTo: box.topAnchor),
            view.bottomAnchor.constraint(equalTo: box.bottomAnchor)
        ])
        let screen = tab.screen
        DispatchQueue.main.async { screen.focus() }
    }
}
