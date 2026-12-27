import SwiftUI
import UniformTypeIdentifiers

/// Tinker: Kestrel OS's own tweak app. Every switch here really changes
/// Kestrel OS. It also backs up and restores Kestrel's settings, and explains
/// which iPadOS system tweaks only a computer-based tool can apply.
@available(iOS 26.0, *)
struct KTinkerApp: View {
    @State private var page: TinkerPage? = .statusBar

    enum TinkerPage: String, CaseIterable, Identifiable {
        case statusBar, island, home, wallpapers, restore, system
        var id: String { rawValue }
        var title: String {
            switch self {
            case .statusBar: return "Status Bar"
            case .island: return "Kestrel Island"
            case .home: return "Home Screen"
            case .wallpapers: return "Wallpapers & Tendies"
            case .restore: return "Back Up & Restore"
            case .system: return "System Tweaks"
            }
        }
        var symbol: String {
            switch self {
            case .statusBar: return "menubar.rectangle"
            case .island: return "capsule.fill"
            case .home: return "square.grid.3x3.fill"
            case .wallpapers: return "photo.stack.fill"
            case .restore: return "arrow.counterclockwise.circle.fill"
            case .system: return "desktopcomputer"
            }
        }
    }

    var body: some View {
        NavigationSplitView {
            List(TinkerPage.allCases, selection: $page) { item in
                Label(item.title, systemImage: item.symbol).tag(item)
            }
            .navigationTitle("Tinker")
            .kPage()
        } detail: {
            NavigationStack {
                Form {
                    switch page ?? .statusBar {
                    case .statusBar: KTinkerStatusBar()
                    case .island: KTinkerIsland()
                    case .home: KTinkerHome()
                    case .wallpapers: KTinkerWallpapers()
                    case .restore: KTinkerRestore()
                    case .system: KTinkerSystem()
                    }
                }
                .navigationTitle((page ?? .statusBar).title)
                .kPage()
            }
        }
    }
}

@available(iOS 26.0, *)
struct KTinkerStatusBar: View {
    @AppStorage("tinker.statusText") private var statusText = ""
    @AppStorage("tinker.showSeconds") private var showSeconds = false
    @AppStorage("tinker.showDate") private var showDate = false
    @AppStorage("tinker.hideBatteryText") private var hideBatteryText = false
    @AppStorage("tinker.hideSignal") private var hideSignal = false
    @AppStorage(SettingsKey.use24h) private var use24h = false

    var body: some View {
        Section {
            TextField("Custom text (like your name)", text: $statusText)
            Toggle("Show Seconds", isOn: $showSeconds)
            Toggle("Show the Date", isOn: $showDate)
            Toggle("24-Hour Time", isOn: $use24h)
            Toggle("Hide Battery Percentage", isOn: $hideBatteryText)
            Toggle("Hide Signal Icon", isOn: $hideSignal)
        } footer: {
            Text("Changes Kestrel OS's status bar on the lock screen and in full-screen Kestrel apps.")
        }
    }
}

@available(iOS 26.0, *)
struct KTinkerIsland: View {
    @AppStorage(KestrelIslandView.enabledKey) private var onHome = true
    @State private var inApps = (LCUtils.appGroupUserDefault.object(forKey: "KestrelIslandOn") as? Bool) ?? true

    var body: some View {
        Section {
            Toggle("Island in Kestrel OS", isOn: $onHome)
            Toggle("Island in Apps You Open", isOn: Binding(get: { inApps }, set: { on in
                inApps = on
                LCUtils.appGroupUserDefault.set(on, forKey: "KestrelIslandOn")
            }))
        } footer: {
            Text("In Kestrel OS the island follows music, timers, the stopwatch, recordings, installs, charging and new notifications. Tap it to open it, tap the small bubble for a second activity, or hold it for Control Center. In apps, tap it for Home, Switch and Hide, or hold it to go home. Reopen an app after changing this.")
        }
    }
}

@available(iOS 26.0, *)
struct KTinkerHome: View {
    @AppStorage(KPageEffect.key) private var pageEffect = 0
    @AppStorage(KStudio.shapeKey) private var shape = 0
    @AppStorage(KStudio.labelsKey) private var hideLabels = false
    @AppStorage(SettingsKey.iconStyle) private var iconStyle = 0

    var body: some View {
        Section {
            Picker("Page-Turn Effect", selection: $pageEffect) {
                ForEach(KPageEffect.allCases) { Text($0.name).tag($0.rawValue) }
            }
        } footer: {
            Text("Plays as you swipe between Home Screen pages.")
        }
        Section("Icons") {
            Picker("Style", selection: $iconStyle) { ForEach(IconStyle.allCases) { Text($0.name).tag($0.rawValue) } }
            Picker("Shape", selection: $shape) { ForEach(KIconShape.names.indices, id: \.self) { Text(KIconShape.names[$0]).tag($0) } }
            Toggle("Hide Names on Kestrel Apps", isOn: $hideLabels)
            NavigationLink("Icon Packs & Fonts") { Form { KStudioPage() }.navigationTitle("Kestrel Studio").kPage() }
        }
    }
}

@available(iOS 26.0, *)
struct KTinkerWallpapers: View {
    var body: some View {
        Section {
            NavigationLink {
                WallpaperSettingsView()
                    .settingsPageMargins()
                    .environmentObject(DataManager.shared.model)
                    .navigationTitle("Home Screen Wallpaper")
                    .kPage()
            } label: {
                Label("Import a .tendies Wallpaper", systemImage: "square.stack.3d.down.forward")
            }
        } footer: {
            Text(".tendies files are layered, moving wallpapers. Import one there and it plays on the Home Screen.")
        }
        Section("Kestrel Wallpapers") {
            KWallpaperPicker()
        }
    }
}

/// Backs up and restores Kestrel OS's own settings to a file.
@available(iOS 26.0, *)
struct KTinkerRestore: View {
    @State private var importing = false
    @State private var message: String?
    @State private var exported: URL?

    private static let prefixes = ["tinker.", "studio.", "os.", "display.", "tool.", "app.", "kestrel.", "update.auto", "store."]
    /// Kestrel switches kept in the shared app group, because apps running
    /// inside Kestrel read them too.
    private static let sharedKeys = ["KestrelIslandOn", "KestrelHomeBarStyle", "KestrelDesktopButton", "KestrelAudioIgnoresSilent"]

    var body: some View {
        Section {
            Button { backUp() } label: { Label("Back Up Kestrel Settings", systemImage: "square.and.arrow.down") }
            if let exported { ShareLink(item: exported) { Label("Share the Backup", systemImage: "square.and.arrow.up") } }
            Button { importing = true } label: { Label("Import a Backup", systemImage: "arrow.counterclockwise") }
        } header: {
            Text("Back Up & Restore")
        } footer: {
            Text("Saves your tweaks, Studio look, wallpaper choices and app settings to Files > Backups, and puts them back later or on another iPad. Restart Kestrel OS after a restore.")
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.propertyList, .data]) { result in
            guard case .success(let url) = result else { return }
            restore(url)
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func backUp() {
        let all = UserDefaults.standard.dictionaryRepresentation()
        var picked = all.filter { key, _ in Self.prefixes.contains { key.hasPrefix($0) } && !key.hasPrefix("os.passcode.") }
        let shared = LCUtils.appGroupUserDefault
        for key in Self.sharedKeys {
            if let value = shared.object(forKey: key) { picked[key] = value }
        }
        guard let data = try? PropertyListSerialization.data(fromPropertyList: picked, format: .xml, options: 0) else {
            message = "Couldn't make the backup."
            return
        }
        let folder = KStore.folder("Files/Backups")
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let url = folder.appendingPathComponent("Kestrel Settings \(stamp).plist")
        do {
            try data.write(to: url, options: .atomic)
            exported = url
            message = "Saved \(picked.count) settings in Files > Backups."
        } catch {
            message = "Couldn't save the backup: \(error.localizedDescription)"
        }
    }

    private func restore(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            message = "That file isn't a Kestrel settings backup."
            return
        }
        var count = 0
        for (key, value) in dict where Self.prefixes.contains(where: { key.hasPrefix($0) }) && !key.hasPrefix("os.passcode.") {
            UserDefaults.standard.set(value, forKey: key)
            count += 1
        }
        for key in Self.sharedKeys {
            if let value = dict[key] {
                LCUtils.appGroupUserDefault.set(value, forKey: key)
                count += 1
            }
        }
        KPaletteStore.shared.reload()
        message = count == 0 ? "That backup had no Kestrel settings in it." : "Restored \(count) settings. Restart Kestrel OS to see all of them."
    }
}

/// What Kestrel can't do from inside an app, said plainly.
@available(iOS 26.0, *)
struct KTinkerSystem: View {
    var body: some View {
        Section {
            Text("Tools that change iPadOS itself, like enabling the system Dynamic Island on other devices, changing the real status bar, the Lock Screen or SpringBoard settings, work by restoring a modified backup from a computer over USB. iPadOS doesn't let any app, Kestrel included, do that from the iPad itself, so Tinker doesn't pretend to.")
        } header: {
            Text("Why some tweaks need a computer")
        }
        Section("What Kestrel changes instead") {
            Label("Kestrel's own status bar", systemImage: "menubar.rectangle")
            Label("Kestrel Island in Kestrel and in apps", systemImage: "capsule.fill")
            Label("Page-turn effects and icon looks", systemImage: "square.grid.3x3.fill")
            Label(".tendies and Kestrel wallpapers", systemImage: "photo.stack.fill")
            Label("Tweaks inside apps with Perch", systemImage: "puzzlepiece.extension.fill")
        }
    }
}
