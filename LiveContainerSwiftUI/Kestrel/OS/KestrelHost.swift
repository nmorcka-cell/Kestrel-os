//
//  KestrelHost.swift
//  Kestrel OS
//
//  Puts the Kestrel OS desktop on top of LiveContainer's own interface.
//  LiveContainer's tab view stays loaded underneath at all times, so its
//  URL handling (certificate import from SideStore, installs, launches)
//  keeps working. The "Apps" icon in Kestrel OS brings it to the front.
//
//  LiveContainer is by Duy Tran Khanh (khanhduytran0), hugeBlack and
//  contributors, licensed under the GNU AGPL v3.0.
//  https://github.com/LiveContainer/LiveContainer
//

import SwiftUI

/// Shared switch between the Kestrel OS desktop and LiveContainer's app manager.
@available(iOS 26.0, *)
@MainActor
final class KestrelBridge: ObservableObject {
    static let shared = KestrelBridge()

    private static let key = "kestrel.showContainer"

    /// True while LiveContainer's app manager is on screen.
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

/// The app's root view: Kestrel OS over LiveContainer.
/// Not marked for iOS 26 itself, so older systems and safe mode get
/// LiveContainer's plain interface.
struct KestrelHostView: View {
    private static let safeMode = KestrelLaunchGuard.beginLaunch()

    var body: some View {
        if #available(iOS 26.0, *) {
            if !Self.safeMode && DataManager.shared.model.multiLCStatus != 2 {
                KestrelDesktopHost()
            } else {
                LCTabView()
            }
        } else {
            LCTabView()
        }
    }
}

/// Counts launches that end within a few seconds. After two such launches
/// in a row, the next one starts LiveContainer's plain interface instead of
/// the Kestrel desktop, so a problem in Kestrel OS can't lock you out.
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
        if safe {
            NSLog("[Kestrel] two short launches in a row, starting LiveContainer's plain interface once")
        }
        return safe
    }
}

/// Kestrel OS on top, LiveContainer's tab view underneath.
@available(iOS 26.0, *)
struct KestrelDesktopHost: View {
    @ObservedObject private var bridge = KestrelBridge.shared
    @EnvironmentObject private var sharedModel: SharedModel

    var body: some View {
        ZStack {
            LCTabView()
                .opacity(bridge.showContainer ? 1 : 0)
                .allowsHitTesting(bridge.showContainer)
                .accessibilityHidden(!bridge.showContainer)
                .overlay(alignment: .bottomLeading) {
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
        // Links and files meant for LiveContainer (installs, certificate
        // import, app launches) bring its manager to the front.
        .onChange(of: sharedModel.deepLink) { _, link in
            if link != nil { bridge.openContainer() }
        }
        .onChange(of: sharedModel.selectedTab) { _, _ in
            bridge.openContainer()
        }
    }
}

/// Floating Liquid Glass button that goes back to the Kestrel OS desktop.
@available(iOS 26.0, *)
struct KestrelReturnButton: View {
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Button {
            KestrelBridge.shared.closeContainer()
        } label: {
            Label("Kestrel OS", systemImage: "bird.fill")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
        }
        .buttonStyle(.glass)
        .padding(.leading, 20)
        // On iPhone the tab bar sits at the bottom, so float above it.
        .padding(.bottom, sizeClass == .compact ? 96 : 28)
        .accessibilityHint("Goes back to the Kestrel OS home screen")
    }
}
