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

    private static let key = "kestrel.showContainer"

    /// True while zContainer's desktop is on screen.
    /// Remembered, so coming back from a guest app lands where you left off.
    @Published var showContainer: Bool {
        didSet { UserDefaults.standard.set(showContainer, forKey: Self.key) }
    }

    private init() {
        showContainer = UserDefaults.standard.bool(forKey: Self.key)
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
