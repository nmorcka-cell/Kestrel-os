import SwiftUI
import UIKit

/// SwiftUI's tab, split and navigation containers draw an opaque background
/// of their own, which would hide the app's backdrop. This looks up the
/// containers of the app it is put behind and clears only those.
@available(iOS 26.0, *)
struct KClearContainers: UIViewRepresentable {
    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ view: Probe, context: Context) { view.clearSoon() }

    final class Probe: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            clearSoon()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            clear()
        }

        /// Now, and again once SwiftUI has made its controllers.
        func clearSoon() {
            guard window != nil else { return }
            for delay in [0, 0.05, 0.3] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.clear() }
            }
        }

        private func clear() {
            guard let window else { return }
            // The same area as this view: other windows' apps look after
            // themselves.
            let area = convert(bounds, to: window)
            var next: UIResponder? = self
            while let responder = next, !(responder is UIViewController) { next = responder.next }
            guard let host = next as? UIViewController else { return }
            for child in host.children { clear(child, within: area, in: window) }
        }

        private func clear(_ controller: UIViewController, within area: CGRect, in window: UIWindow) {
            guard controller.isViewLoaded, controller.view.window === window,
                  area.insetBy(dx: -2, dy: -60).contains(controller.view.convert(controller.view.bounds, to: window)) else { return }
            if controller.view.backgroundColor != .clear { controller.view.backgroundColor = .clear }
            // Bars inside a window get no side margin, so large titles would
            // touch its edge.
            if let bar = (controller as? UINavigationController)?.navigationBar, bar.directionalLayoutMargins.leading < 16 {
                bar.directionalLayoutMargins.leading = 20
                bar.directionalLayoutMargins.trailing = 20
            }
            for child in controller.children { clear(child, within: area, in: window) }
        }
    }
}

@available(iOS 26.0, *)
private struct KPageStyle: ViewModifier {
    @AppStorage(KAppBackdrop.enabledKey) private var enabled = true

    func body(content: Content) -> some View {
        if enabled {
            content
                .scrollContentBackground(.hidden)
                .containerBackground(.clear, for: .navigation)
        } else {
            content
        }
    }
}

@available(iOS 26.0, *)
extension View {
    /// Lets the app's backdrop show through a page inside a navigation stack.
    /// Sheets have no backdrop, so their forms use
    /// `scrollContentBackground(.visible)` instead.
    func kPage() -> some View { modifier(KPageStyle()) }
}
