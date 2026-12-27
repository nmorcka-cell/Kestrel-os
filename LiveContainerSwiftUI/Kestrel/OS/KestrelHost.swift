//
//  KestrelHost.swift
//  Kestrel OS
//
//  Since Kestrel OS 4.0, zContainer's Home Screen is Kestrel OS's home
//  screen. Kestrel OS's own layer sits on top of it: the lock screen,
//  Kestrel app windows, the menu bar, Control Center, Notification Center,
//  Spotlight and banners. Where that layer shows nothing, touches reach the
//  Home Screen underneath.
//
//  zContainer is by Jonny (Jonny-Zhou / Jonny-Labs), with its desktop form
//  from Zeus's zContainer, based on LiveContainer by Duy Tran Khanh
//  (khanhduytran0), hugeBlack and contributors. All GNU AGPL v3.0.
//

import SwiftUI

/// Shared state between Kestrel OS's layer and zContainer's Home Screen.
@available(iOS 26.0, *)
@MainActor
final class KestrelBridge: ObservableObject {
    static let shared = KestrelBridge()

    /// True while zContainer's Home Screen is what you see and touch: Kestrel
    /// OS isn't locked or booting and no full-screen Kestrel app covers it.
    @Published var showContainer = false {
        didSet {
            guard oldValue != showContainer else { return }
            syncWindows()
        }
    }

    /// Kestrel OS's lock screen hides the app desktop's window dock and any
    /// app windows, so nothing from it floats over the lock screen.
    private func syncWindows() {
        let manager = MultitaskDockManager.shared
        MultitaskDockManager.kestrelDesktopInFront = !showContainer
        if !showContainer, MultitaskDockManager.hasVisibleGuestWindow {
            manager.minimizeAllWindows()
        }
        manager.kestrelDesktopChanged()
        HostHomeButtonController.shared.refreshSurface()
    }

    /// Installs .ipa files through zContainer's own installer. Set once the
    /// Home Screen's model exists; Perch and Settings use it.
    var installIPAs: (([URL]) -> Void)?
    /// Puts a Kestrel app's icon back on the Home Screen.
    var restoreHomeIcon: ((String) -> Void)?
    /// Sets the zContainer Home Screen wallpaper (set by KestrelDesktopHost).
    var setHomeWallpaper: ((Data) async -> Bool)?
    /// The custom widget whose editor is showing.
    @Published var editingCustomWidget: KCustomWidgetSheetItem?

    private init() {
        UserDefaults.standard.removeObject(forKey: "kestrel.showContainer")
        MultitaskDockManager.kestrelDesktopInFront = true
        // A guest app in a window asks the host to go home with this
        // notification when its floating button is tapped. zContainer
        // minimizes the window; Kestrel OS puts its own windows aside too.
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            nil,
            { _, _, _, _, _ in
                DispatchQueue.main.async {
                    KestrelBridge.shared.closeContainer()
                }
            },
            "com.kdt.livecontainer.goHome" as CFString,
            nil,
            .deliverImmediately
        )
    }

    /// Turns zContainer's floating exit button on in apps the first time
    /// Kestrel OS runs. It can still be turned off in zContainer's Settings.
    static func enableExitButtonByDefault() {
        HomeButtonSetting.migrateIfNeeded()
        let shared = LCUtils.appGroupUserDefault
        if shared.object(forKey: HomeButtonSetting.key) == nil {
            shared.set(true, forKey: HomeButtonSetting.key)
        }
    }

    /// Shows the Home Screen: unlocks and puts Kestrel windows aside.
    /// Links and files for zContainer call it, so their sheets show.
    func openContainer() {
        let os = OSState.shared
        if os.isLocked { os.unlock() }
        os.goHome()
    }

    /// A guest app went home: Kestrel OS has nothing to do but stay out of
    /// the way.
    func closeContainer() {
        OSState.shared.closeOverlays()
    }

    func openKestrelApp(_ app: AppID, payload: String?, newWindow: Bool) {
        let os = OSState.shared
        if os.isLocked { os.unlock() }
        os.open(app, payload: payload, newWindow: newWindow)
    }

    func showSpotlight() {
        let os = OSState.shared
        if os.isLocked { os.unlock() }
        os.toggleSearch(true)
    }
}

/// The app's root view: Kestrel OS's layer over zContainer's Home Screen.
/// Not marked for iOS 26 itself, so older systems and safe mode get
/// zContainer's own desktop.
struct KestrelHostView: View {
    var body: some View {
        if #available(iOS 26.0, *) {
            let _ = KestrelBridge.enableExitButtonByDefault()
            if !KestrelLaunchGuard.safeMode && DataManager.shared.model.multiLCStatus != 2 {
                KestrelDesktopHost()
            } else {
                AppRootView()
            }
        } else {
            AppRootView()
        }
    }
}

/// Counts launches that end within a few seconds. After two such launches
/// in a row, the next one starts zContainer's own desktop without Kestrel
/// OS's layer, so a problem in Kestrel OS can't lock you out.
enum KestrelLaunchGuard {
    private static let key = "kestrel.unfinishedLaunches"

    /// Whether this launch runs without Kestrel OS's layer. Worked out once.
    static let safeMode: Bool = {
        let defaults = UserDefaults.standard
        let unfinished = defaults.integer(forKey: key)
        let safe = unfinished >= 2
        defaults.set(safe ? 0 : unfinished + 1, forKey: key)
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
            UserDefaults.standard.set(0, forKey: key)
        }
        return safe
    }()
}

/// zContainer's Home Screen with Kestrel OS's layer on top.
@available(iOS 26.0, *)
struct KestrelDesktopHost: View {
    /// Installs a link a store left while it ran inside Kestrel.
    private func runPendingInstall() {
        let defaults = LCUtils.appGroupUserDefault
        guard let text = defaults.string(forKey: "KestrelPendingInstallURL") else { return }
        defaults.removeObject(forKey: "KestrelPendingInstallURL")
        guard let url = URL(string: text), let link = AppLink(url: url) else { return }
        let coordinator = launcher
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            coordinator.handle(link)
        }
    }

    @ObservedObject private var bridge = KestrelBridge.shared
    @ObservedObject private var updater = KUpdater.shared
    @Environment(HomeScreenModel.self) private var home
    @Environment(WallpaperStore.self) private var wallpaperStore
    @Environment(AppLaunchCoordinator.self) private var launcher
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            AppRootView()
                .accessibilityHidden(!bridge.showContainer)
            OSRootView()
                .modifier(KStudioFont())
        }
        .modifier(KDisplayFilters())
        .sheet(item: $bridge.editingCustomWidget) { item in
            KCustomWidgetEditor(id: item.id)
        }
        .alert("\(updater.releaseName) is available", isPresented: $updater.offering) {
            Button("Update Now") { Task { await updater.install() } }
            Button("Later", role: .cancel) {}
        } message: {
            Text("SideStore installs it over this copy. Your apps and data stay.")
        }
        .statusBarHidden(!bridge.showContainer)
        .persistentSystemOverlays(bridge.showContainer ? .automatic : .hidden)
        .onAppear {
            #if targetEnvironment(simulator)
            KSimulatorTest.start(home: home)
            #endif
            let model = home
            bridge.installIPAs = { urls in
                model.installPickedFiles(urls)
            }
            bridge.restoreHomeIcon = { id in
                model.restoreKestrelIcon(id)
            }
            let store = wallpaperStore
            bridge.setHomeWallpaper = { data in
                do {
                    try await store.set(data)
                    return true
                } catch {
                    return false
                }
            }
            HostHomeButtonController.shared.refreshSurface()
            KAudio.configure()
            KStudio.registerAll()
            KSignQueue.shared.installer = launcher
            Task { await KSignWarnings.check() }
            runPendingInstall()
            Task { await updater.checkOnOpen() }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            runPendingInstall()
            Task {
                await updater.checkOnOpen()
                await KSignWarnings.check()
            }
        }
    }
}
