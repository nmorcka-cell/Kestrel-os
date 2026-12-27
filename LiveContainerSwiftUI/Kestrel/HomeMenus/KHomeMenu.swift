//
//  KHomeMenu.swift
//  Kestrel OS
//
//  Which home menu Kestrel OS shows. All three show the same installed apps
//  and open them the same way. Switching changes the view only: each menu
//  keeps its own order, folders and widgets for when you come back.
//
import SwiftUI

enum KHomeMenu: String, CaseIterable, Identifiable {
    case zcontainer, kestrel, livecontainer

    static let key = "os.homeMenu"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .zcontainer: return "zContainer"
        case .kestrel: return "Kestrel"
        case .livecontainer: return "LiveContainer"
        }
    }

    var summary: String {
        switch self {
        case .zcontainer: return "Pages of icons with folders, widgets and a dock, by the Zeus team."
        case .kestrel: return "One scrolling page made for Kestrel OS: widgets, your apps and a dock."
        case .livecontainer: return "A plain list of your apps with a Run button each, by the LiveContainer team."
        }
    }

    var symbol: String {
        switch self {
        case .zcontainer: return "square.grid.3x3.fill"
        case .kestrel: return "bird.fill"
        case .livecontainer: return "list.bullet.rectangle.fill"
        }
    }

    static var current: KHomeMenu { KHomeMenu(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .zcontainer }
}

/// Shows the chosen menu in place of zContainer's own icons. The wallpaper
/// under it and the questions over it (installs, errors) belong to the Home
/// Screen and stay, whichever menu is on.
struct KHomeMenuHost<Springboard: View>: View {
    @AppStorage(KHomeMenu.key) private var menu = KHomeMenu.zcontainer
    @ViewBuilder var springboard: Springboard

    private var showsOther: Bool { KestrelHomeApps.isEnabled && menu != .zcontainer }

    var body: some View {
        ZStack {
            // It stays in place when hidden: starting up, installing and
            // opening apps all rely on it being laid out.
            springboard
                .opacity(showsOther ? 0 : 1)
                .allowsHitTesting(!showsOther)
                .accessibilityHidden(showsOther)
            if #available(iOS 26.0, *), showsOther {
                Group {
                    if menu == .kestrel { KOwnHome() } else { KLiveContainerHome() }
                }
                .environmentObject(OSState.shared)
                .transition(.opacity)
            }
        }
    }
}

/// The rows in Settings > Home Screen that pick a menu.
@available(iOS 26.0, *)
struct KHomeMenuPicker: View {
    @AppStorage(KHomeMenu.key) private var menu = KHomeMenu.zcontainer
    @Environment(HomeScreenModel.self) private var home

    var body: some View {
        Section {
            ForEach(KHomeMenu.allCases) { item in
                Button {
                    KDevice.tap()
                    home.endEditing()
                    withAnimation(.smooth) { menu = item }
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: item.symbol).font(.title2).frame(width: 34).foregroundStyle(Color.accentColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).font(.headline).foregroundStyle(.primary)
                            Text(item.summary).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: menu == item ? "checkmark.circle.fill" : "circle")
                            .font(.title3).foregroundStyle(menu == item ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(menu == item ? .isSelected : [])
            }
        } header: {
            Text("Home Menu")
        } footer: {
            Text("All three show the same apps. Each keeps its own layout, so you can switch back any time. Every menu has a way to these settings.")
        }
    }
}

/// The menu that every home menu has: switch menus, or go to Settings.
@available(iOS 26.0, *)
struct KHomeMenuSwitcher: View {
    @AppStorage(KHomeMenu.key) private var menu = KHomeMenu.zcontainer

    var body: some View {
        Picker("Home Menu", systemImage: "rectangle.3.group", selection: $menu.animation(.smooth)) {
            ForEach(KHomeMenu.allCases) { Label($0.name, systemImage: $0.symbol).tag($0) }
        }
        .pickerStyle(.menu)
        Button("Home Screen Settings", systemImage: "gearshape") { OSState.shared.open(.settings, payload: "home") }
    }
}

// MARK: - LiveContainer's list

/// LiveContainer's app list, with a small bar under it for Kestrel's own apps.
@available(iOS 26.0, *)
struct KLiveContainerHome: View {
    @ObservedObject private var os = OSState.shared
    @Environment(SystemAppearance.self) private var system

    var body: some View {
        LCAppListView()
            .environment(\.colorScheme, system.isDark ? .dark : .light)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 8) {
                    button("Kestrel Apps", "square.grid.2x2.fill") { os.toggleAppLibrary(true) }
                    button("Search", "magnifyingglass") { os.toggleSearch(true) }
                    button("Terminal", "terminal.fill") { os.open(.terminal) }
                    button("Kestrel Store", "bag.fill") { os.open(.store) }
                    button("Settings", "gearshape.fill") { os.open(.settings) }
                    Menu { KHomeMenuSwitcher() } label: {
                        Label("Home Menu", systemImage: "rectangle.3.group").labelStyle(.iconOnly).frame(width: 46, height: 46).contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                }
                .font(.title3)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .kestrelGlass(Capsule())
                .padding(.bottom, 14)
            }
            .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }

    private func button(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: symbol) { KDevice.tap(); action() }
            .labelStyle(.iconOnly)
            .frame(width: 46, height: 46)
            .contentShape(.circle)
            .buttonStyle(.plain)
    }
}
