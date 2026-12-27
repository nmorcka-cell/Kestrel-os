//
//  KOwnHome.swift
//  Kestrel OS
//
//  Kestrel's own home menu: one page that scrolls, with widgets on top, all
//  apps in the order you drag them into, and a dock. It grew from the home
//  screen Kestrel OS had before 4.0.
//
import SwiftUI
import UniformTypeIdentifiers

/// What the page holds, saved in Kestrel's data folder.
@available(iOS 26.0, *)
@MainActor
final class KOwnHomeStore: ObservableObject {
    static let shared = KOwnHomeStore()

    struct Saved: Codable {
        var order: [String] = []
        var dock: [String] = ["store", "terminal", "files", "browser", "music", "settings"].map { "kestrel." + $0 }
        var hidden: [String] = []
        var widgets = ["clock", "weather", "calendar", "battery"]
    }

    @Published private(set) var saved: Saved

    private init() { saved = KStore.load(Saved.self, from: "own-home.json") ?? Saved() }

    private func change(_ edit: (inout Saved) -> Void) {
        withAnimation(.snappy) { edit(&saved) }
        KStore.save(saved, to: "own-home.json")
    }

    /// All apps in the saved order. New ones come last, by name.
    func sorted(_ apps: [KLibraryApp]) -> [KLibraryApp] {
        let places = Dictionary(saved.order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return apps.sorted { a, b in
            let x = places[a.id] ?? .max, y = places[b.id] ?? .max
            return x == y ? a.name.localizedStandardCompare(b.name) == .orderedAscending : x < y
        }
    }

    func move(_ id: String, before target: String, in ids: [String]) {
        guard id != target, let to = ids.firstIndex(of: target) else { return }
        var ids = ids
        let from = ids.firstIndex(of: id)
        ids.removeAll { $0 == id }
        // Dropped on something further along, it goes after it, as it looks.
        let place = (ids.firstIndex(of: target) ?? to) + ((from ?? .max) < to ? 1 : 0)
        ids.insert(id, at: min(place, ids.count))
        change { saved in saved.order = ids; saved.dock.removeAll { $0 == id } }
    }

    func dock(_ id: String, before target: String? = nil) {
        change { saved in
            saved.dock.removeAll { $0 == id }
            var place = saved.dock.count
            if let target, let found = saved.dock.firstIndex(of: target) { place = found }
            saved.dock.insert(id, at: place)
            // As many as fit across.
            if saved.dock.count > 10 { saved.dock.removeLast() }
        }
    }

    func undock(_ id: String) { change { saved in saved.dock.removeAll { $0 == id } } }
    func hide(_ id: String) { change { saved in saved.hidden.append(id); saved.dock.removeAll { $0 == id } } }
    func showAll() { change { $0.hidden = [] } }
    func sortByName() { change { $0.order = [] } }

    func setWidget(_ kind: String, on: Bool) {
        change { saved in
            saved.widgets.removeAll { $0 == kind }
            if on { saved.widgets.append(kind) }
        }
    }
}

@available(iOS 26.0, *)
struct KOwnHome: View {
    @Environment(HomeScreenModel.self) private var home
    @ObservedObject private var store = KOwnHomeStore.shared
    @ObservedObject private var os = OSState.shared
    @AppStorage(SettingsKey.showLabels) private var showLabels = true
    @AppStorage("os.ownHome.size") private var iconSize = 76.0
    @State private var dropTarget: String?

    private static let kinds = ["clock", "weather", "calendar", "battery", "music", "reminders", "notes", "photos", "screentime", "worldclock"]

    var body: some View {
        let all = KAppLibrary.apps(installed: Array(home.apps.values))
        let shown = store.sorted(all.filter { !store.saved.hidden.contains($0.id) })
        let dock = store.saved.dock.compactMap { id in all.first { $0.id == id } }
        let page = shown.filter { !store.saved.dock.contains($0.id) }

        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 30) {
                    if !store.saved.widgets.isEmpty { widgets }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: iconSize + 20), spacing: 14)], spacing: 22) {
                        ForEach(page) { app in
                            icon(app, label: showLabels)
                                .dropDestination(for: String.self) { items, _ in
                                    guard let id = items.first else { return false }
                                    store.move(id, before: app.id, in: page.map(\.id))
                                    return true
                                } isTargeted: { dropTarget = $0 ? app.id : (dropTarget == app.id ? nil : dropTarget) }
                        }
                    }
                }
                .frame(maxWidth: 980)
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            bottom(dock)
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }

    private var widgets: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 16) {
                ForEach(store.saved.widgets, id: \.self) { kind in
                    let isWide = ["calendar", "music", "reminders"].contains(kind)
                    KWidgetView(kind: kind, wide: isWide, size: CGSize(width: isWide ? 330 : 157, height: 157))
                        .onTapGesture { KestrelHomeApps.openWidget("k\(kind)-") }
                        .contextMenu { Button("Remove Widget", systemImage: "minus.circle", role: .destructive) { store.setWidget(kind, on: false) } }
                }
            }
            .padding(.horizontal, 2)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private func bottom(_ dock: [KLibraryApp]) -> some View {
        GlassEffectContainer(spacing: 14) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Button { os.toggleSearch(true) } label: {
                        Label("Search", systemImage: "magnifyingglass").font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 18).frame(height: 38).contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .kestrelGlass(Capsule(), interactive: true)
                    Menu { options } label: {
                        Label("Home Options", systemImage: "ellipsis").labelStyle(.iconOnly).font(.subheadline.weight(.bold)).frame(width: 38, height: 38).contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .kestrelGlass(Circle(), interactive: true)
                }
                HStack(spacing: 16) {
                    ForEach(dock) { app in
                        icon(app, label: false, size: min(iconSize, 66))
                            .dropDestination(for: String.self) { items, _ in
                                guard let id = items.first else { return false }
                                store.dock(id, before: app.id)
                                return true
                            }
                    }
                    if dock.isEmpty { Text("Drag apps here").font(.callout).opacity(0.7).frame(width: 200, height: 56) }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .kestrelGlass(RoundedRectangle(cornerRadius: 34, style: .continuous))
                .dropDestination(for: String.self) { items, _ in
                    guard let id = items.first else { return false }
                    store.dock(id)
                    return true
                }
            }
        }
        .padding(.bottom, 14)
    }

    @ViewBuilder private var options: some View {
        Menu("Widgets", systemImage: "square.grid.2x2") {
            ForEach(Self.kinds, id: \.self) { kind in
                Toggle(KestrelAddWidgetMenu.name(kind), isOn: Binding(get: { store.saved.widgets.contains(kind) }, set: { store.setWidget(kind, on: $0) }))
            }
        }
        Picker("Icon Size", systemImage: "textformat.size", selection: $iconSize) {
            Text("Small").tag(60.0)
            Text("Medium").tag(76.0)
            Text("Large").tag(94.0)
        }
        .pickerStyle(.menu)
        Toggle("App Names", isOn: $showLabels)
        Button("Sort by Name", systemImage: "arrow.up.arrow.down") { store.sortByName() }
        if !store.saved.hidden.isEmpty { Button("Show Hidden Apps (\(store.saved.hidden.count))", systemImage: "eye") { store.showAll() } }
        Divider()
        Button("Install an App", systemImage: "plus.app") { home.chooseIPA() }
        Button("Edit Wallpaper", systemImage: "photo") { home.chooseWallpaper() }
        KHomeMenuSwitcher()
    }

    private func icon(_ app: KLibraryApp, label: Bool, size: Double? = nil) -> some View {
        let size = size ?? iconSize
        return Button { open(app) } label: {
            VStack(spacing: 7) {
                KLibraryIcon(app: app, size: size)
                    .shadow(color: .black.opacity(0.22), radius: 7, y: 4)
                if label {
                    Text(app.name).font(.caption.weight(.medium)).lineLimit(1).shadow(color: .black.opacity(0.5), radius: 3)
                }
            }
            .frame(maxWidth: label ? .infinity : nil)
            .scaleEffect(dropTarget == app.id ? 1.08 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(app.name)
        .draggable(app.id) { KLibraryIcon(app: app, size: size) }
        .contextMenu {
            switch app.kind {
            case .kestrel(let id): KestrelHomeIconMenuItems(id: id.rawValue)
            case .installed(let model): HomeAppMenu(app: model, showsEditHomeScreen: false)
            }
            Divider()
            if store.saved.dock.contains(app.id) {
                Button("Remove From Dock", systemImage: "dock.arrow.up.rectangle") { store.undock(app.id) }
            } else {
                Button("Add to Dock", systemImage: "dock.arrow.down.rectangle") { store.dock(app.id) }
            }
            Button("Hide", systemImage: "eye.slash") { store.hide(app.id) }
        }
    }

    private func open(_ app: KLibraryApp) {
        switch app.kind {
        case .kestrel(let id): os.open(id)
        case .installed(let model): home.launch(model)
        }
    }
}
