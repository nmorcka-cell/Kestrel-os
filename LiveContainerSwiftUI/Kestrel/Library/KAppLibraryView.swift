import SwiftUI

/// The App Library: every Kestrel app and installed app, in folders by kind,
/// with search and an A to Z list. Opened from its icon, Spotlight, Control
/// Center or a swipe in from the right edge.
@available(iOS 26.0, *)
struct KAppLibraryView: View {
    @EnvironmentObject private var os: OSState
    @Environment(HomeScreenModel.self) private var home
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var recents = KRecents.shared
    @AppStorage("os.library.list") private var showsList = false
    @State private var query = ""
    @State private var openFolder: KLibraryFolder?
    @State private var drag = 0.0
    @FocusState private var searching: Bool
    @Namespace private var zoom

    private var spring: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.84)
    }

    var body: some View {
        let apps = KAppLibrary.apps(installed: Array(home.apps.values))
        let text = query.trimmingCharacters(in: .whitespaces)
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
                .onTapGesture(perform: close)
                .accessibilityHidden(true)

            VStack(spacing: 14) {
                header
                Group {
                    if !text.isEmpty {
                        let matches = apps.filter { $0.name.localizedStandardContains(text) || $0.category.localizedStandardContains(text) }
                        if matches.isEmpty {
                            ContentUnavailableView.search(text: text)
                        } else {
                            KLibraryList(apps: matches, showsLetters: false, open: open)
                        }
                    } else if showsList {
                        KLibraryList(apps: apps, showsLetters: true, open: open)
                    } else {
                        folderGrid(KAppLibrary.folders(of: apps, recents: recents.apps))
                    }
                }
                .transition(.opacity)
            }
            .frame(maxWidth: 1080)
            .padding(.top, 14)
            .scaleEffect(openFolder == nil ? 1 : 0.94)
            .blur(radius: openFolder == nil ? 0 : 12)
            .allowsHitTesting(openFolder == nil)
            .accessibilityHidden(openFolder != nil)

            if let folder = openFolder {
                KLibraryFolderPanel(folder: folder, zoom: zoom, open: open) {
                    withAnimation(spring) { openFolder = nil }
                }
                .zIndex(1)
            }
        }
        .offset(x: max(0, drag))
        .simultaneousGesture(swipeAway)
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
    }

    private var header: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").accessibilityHidden(true)
                TextField("App Library", text: $query)
                    .focused($searching)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit(openFirstMatch)
                if !query.isEmpty {
                    Button("Clear", systemImage: "xmark.circle.fill") { query = "" }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.title3)
            .padding(.horizontal, 18)
            .frame(minHeight: 50)
            .kestrelGlass(Capsule())

            roundButton(showsList ? "Show Folders" : "Show A to Z", showsList ? "square.grid.2x2.fill" : "list.bullet") {
                withAnimation(spring) { showsList.toggle() }
            }
            roundButton("Close", "xmark", action: close)
        }
        .padding(.horizontal, 20)
    }

    private func roundButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 50, height: 50)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .kestrelGlass(Circle(), interactive: true)
    }

    private func folderGrid(_ folders: [KLibraryFolder]) -> some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .regular ? 190 : 150), spacing: 22)], spacing: 24) {
                ForEach(folders) { folder in
                    KLibraryFolderTile(folder: folder, zoom: zoom, isOpen: openFolder?.id == folder.id, open: open) {
                        KDevice.tap()
                        withAnimation(spring) { openFolder = folder }
                    }
                    .scrollTransition(.interactive) { [reduceMotion] view, phase in
                        view
                            .scaleEffect(phase.isIdentity || reduceMotion ? 1 : 0.9)
                            .opacity(phase.isIdentity ? 1 : 0.4)
                    }
                }
            }
            .padding(24)
        }
        .scrollIndicators(.hidden)
    }

    private var swipeAway: some Gesture {
        DragGesture(minimumDistance: 24)
            .onChanged { value in
                guard openFolder == nil, value.translation.width > abs(value.translation.height) * 1.5 else { return }
                drag = value.translation.width
            }
            .onEnded { value in
                if drag > 0 && (value.translation.width > 140 || value.predictedEndTranslation.width > 420) {
                    close()
                } else {
                    withAnimation(spring) { drag = 0 }
                }
            }
    }

    private func close() {
        searching = false
        os.toggleAppLibrary(false)
    }

    private func openFirstMatch() {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        let apps = KAppLibrary.apps(installed: Array(home.apps.values))
        if let first = apps.first(where: { $0.name.localizedStandardContains(text) }) { open(first) }
    }

    private func open(_ app: KLibraryApp) {
        close()
        switch app.kind {
        case .kestrel(let id): os.open(id)
        case .installed(let model): home.launch(model)
        }
    }
}

/// An app's icon in the App Library, whichever kind of app it is.
@available(iOS 26.0, *)
struct KLibraryIcon: View {
    let app: KLibraryApp
    let size: Double

    @Environment(\.prefersDarkAppIcons) private var isDark

    var body: some View {
        switch app.kind {
        case .kestrel(let id):
            AppIcon(app: id, size: size)
        case .installed(let model):
            HomeAppIconImage(app: model, isDark: isDark)
                .frame(width: size, height: size)
                .clipShape(.rect(cornerRadius: size * 0.225))
                .overlay { KStudioGuestIcon(bundleID: model.bundleIdentifier, size: size) }
        }
    }
}
