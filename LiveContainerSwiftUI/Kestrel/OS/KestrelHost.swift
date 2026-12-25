//
//  KestrelHost.swift
//  Kestrel OS
//
//  Puts the Kestrel OS desktop on top of zContainer's desktop.
//  zContainer's root view stays loaded underneath at all times, so its
//  URL handling (certificate import, installs, launches) keeps working.
//  The "Apps" icon in Kestrel OS brings it to the front.
//
//  zContainer is by Jonny (Jonny-Zhou / Jonny-Labs), with its desktop form
//  from Zeus's zContainer, based on LiveContainer by Duy Tran Khanh
//  (khanhduytran0), hugeBlack and contributors. All GNU AGPL v3.0.
//

import SwiftUI

/// Shared switch between the Kestrel OS desktop and zContainer's app desktop.
@available(iOS 26.0, *)
@MainActor
final class KestrelBridge: ObservableObject {
    static let shared = KestrelBridge()

    /// True while zContainer's desktop is on screen.
    /// Not remembered: leaving an app with the floating button, or opening
    /// Kestrel OS again, always lands on the Kestrel OS home screen.
    @Published var showContainer = false {
        didSet { syncWindows() }
    }

    /// Kestrel OS's desktop hides the app desktop's window dock and any app
    /// windows, so nothing from the app desktop floats over Kestrel's apps.
    private func syncWindows() {
        guard #available(iOS 16.0, *) else { return }
        let manager = MultitaskDockManager.shared
        MultitaskDockManager.kestrelDesktopInFront = !showContainer
        if !showContainer, MultitaskDockManager.hasVisibleGuestWindow {
            manager.minimizeAllWindows()
        }
        manager.kestrelDesktopChanged()
    }

    /// Installs .ipa files through zContainer's own installer.
    /// Set by the desktop host once zContainer's home model exists; Perch uses it
    /// for app packages.
    var installIPAs: (([URL]) -> Void)?

    private init() {
        UserDefaults.standard.removeObject(forKey: "kestrel.showContainer")
        if #available(iOS 16.0, *) {
            MultitaskDockManager.kestrelDesktopInFront = true
        }
        // A guest app in a window (multitasking) asks the host to go home with
        // this notification when its floating button is tapped. zContainer
        // minimizes the window; Kestrel OS also comes to the front.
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

    func openContainer() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.88)) {
            showContainer = true
        }
    }

    func closeContainer() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.88)) {
            showContainer = false
        }
    }
}

/// The app's root view: Kestrel OS over zContainer's desktop.
/// Not marked for iOS 26 itself, so older systems and safe mode get
/// zContainer's own desktop.
struct KestrelHostView: View {
    private static let safeMode = KestrelLaunchGuard.beginLaunch()

    var body: some View {
        if #available(iOS 26.0, *) {
            let _ = KestrelBridge.enableExitButtonByDefault()
            if !Self.safeMode && DataManager.shared.model.multiLCStatus != 2 {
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
/// in a row, the next one starts zContainer's own desktop instead of the
/// Kestrel desktop, so a problem in Kestrel OS can't lock you out.
enum KestrelLaunchGuard {
    private static let key = "kestrel.unfinishedLaunches"

    static func beginLaunch() -> Bool {
        let defaults = UserDefaults.standard
        let unfinished = defaults.integer(forKey: key)
        let safe = unfinished >= 2
        defaults.set(safe ? 0 : unfinished + 1, forKey: key)
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
            UserDefaults.standard.set(0, forKey: key)
        }
        return safe
    }
}

/// Kestrel OS on top, zContainer's desktop underneath.
@available(iOS 26.0, *)
struct KestrelDesktopHost: View {
    @ObservedObject private var bridge = KestrelBridge.shared
    @Environment(HomeScreenModel.self) private var home

    var body: some View {
        ZStack {
            AppRootView()
                .opacity(bridge.showContainer ? 1 : 0)
                .allowsHitTesting(bridge.showContainer)
                .accessibilityHidden(!bridge.showContainer)
                .overlay(alignment: .topLeading) {
                    if bridge.showContainer {
                        KestrelReturnButton()
                            .transition(.scale.combined(with: .opacity))
                    }
                }

            OSRootView()
                .opacity(bridge.showContainer ? 0 : 1)
                .scaleEffect(bridge.showContainer ? 1.06 : 1)
                .allowsHitTesting(!bridge.showContainer)
                .accessibilityHidden(bridge.showContainer)
        }
        // zContainer's floating Home button lives in its own window,
        // so it is shown only while zContainer is in front.
        .onChange(of: bridge.showContainer) { _, _ in
            HostHomeButtonController.shared.refreshSurface()
        }
        .onAppear {
            let model = home
            bridge.installIPAs = { urls in
                model.installPickedFiles(urls)
            }
        }
    }
}

/// Small Liquid Glass button that goes back to the Kestrel OS desktop.
@available(iOS 26.0, *)
struct KestrelReturnButton: View {
    var body: some View {
        Button {
            KestrelBridge.shared.closeContainer()
        } label: {
            Image(systemName: "bird.fill")
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 30, height: 30)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .padding(.leading, 14)
        .padding(.top, 34)
        .accessibilityLabel("Kestrel OS")
        .accessibilityHint("Goes back to the Kestrel OS home screen")
    }
}
