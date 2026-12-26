//  Modified for Kestrel OS on 2026-12-26 (zContainer's own settings and Zeus screens removed).
//
//  SettingsView.swift
//  LiveContainerSwiftUI
//

import SwiftUI
import UIKit

/// The Settings of safe mode, when Kestrel's own desktop doesn't run after
/// crashes. Everywhere else, Kestrel's Settings app opens instead.
struct SettingsView: View {
    @Environment(HomeScreenModel.self) private var model

    var body: some View {
        NavigationStack {
            List { EngineOptions() }
                .navigationTitle("Settings")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { model.dismissPresentedScreen() } }
                }
                .background(SettingsPopGestureBridge { model.dismissPresentedScreen() })
        }
    }
}

/// Gives Settings' last swipe somewhere to go
/// (2.0.0.58): pages pop level by level on UIKit's
/// own interactive pop recognizer, untouched, and a
/// root-level edge swipe closes Settings back to
/// the desktop. The root swipe is a separate edge
/// recognizer that only begins at the root; the
/// pop recognizer's delegate is UIKit's own and
/// must never be replaced — replacing it breaks
/// the pop transition itself (the .57 bridge did,
/// and swipe-back died with it).
struct SettingsPopGestureBridge: UIViewControllerRepresentable {
    let onRootSwipe: () -> Void

    func makeUIViewController(context: Context) -> SettingsPopGestureHost {
        let host = SettingsPopGestureHost()
        host.onRootSwipe = onRootSwipe
        return host
    }

    func updateUIViewController(_ host: SettingsPopGestureHost, context: Context) {
        host.onRootSwipe = onRootSwipe
        host.install()
    }
}

final class SettingsPopGestureHost: UIViewController, UIGestureRecognizerDelegate {
    var onRootSwipe: (() -> Void)?
    private weak var installedNav: UINavigationController?
    private var rootSwipe: UIScreenEdgePanGestureRecognizer?

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        install()
    }

    func install() {
        guard let nav = navigationController else { return }
        nav.interactivePopGestureRecognizer?.isEnabled = true
        guard installedNav !== nav else { return }
        installedNav = nav
        let swipe = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(rootSwipeChanged(_:)))
        swipe.edges = .left
        swipe.delegate = self
        swipe.cancelsTouchesInView = false
        nav.view.addGestureRecognizer(swipe)
        rootSwipe = swipe
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        // The root swipe only runs at the root; with a
        // page pushed the native pop recognizer owns
        // the edge.
        (installedNav?.viewControllers.count ?? 0) <= 1
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }

    @objc private func rootSwipeChanged(_ gesture: UIScreenEdgePanGestureRecognizer) {
        guard gesture.state == .ended,
              let nav = installedNav,
              nav.viewControllers.count <= 1 else { return }
        let translation = gesture.translation(in: gesture.view)
        if translation.x > 60 {
            onRootSwipe?()
        }
    }
}
