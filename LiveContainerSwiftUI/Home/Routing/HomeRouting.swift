//  Modified for Kestrel OS on 2026-12-26 (links from stores running inside Kestrel).
//
//  HomeRouting.swift
//  LiveContainerSwiftUI
//  Modified for Kestrel OS on 2026-12-25 (marked "Kestrel OS" below).
//

import SwiftUI

/// Connects the main window's root view to the HomeRouter: runs the launch
/// checks when the window opens, routes the URLs zContainer is opened with,
/// tells the router when the window comes to the front, stops being the active
/// one or goes to the background, notices when the window closes, and shows
/// what the router and the AppLaunchCoordinator ask for, including a
/// certificate sent to zContainer. `onRoute` hears each route after the
/// router sent it on, so the root view can bring up the screen it concerns.
/// It also hears the requests from Zeus that the window finds as it comes
/// to the front, just before the router takes them.
struct HomeRouting: ViewModifier {
    let router: HomeRouter
    let onRoute: @MainActor (HomeRoute) -> Void

    @EnvironmentObject private var sceneDelegate: SceneDelegate
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        @Bindable var router = router

        content
            .appLaunchPresentations(router.coordinator)
            .alert(
                "lc.common.error".loc,
                isPresented: Binding<Bool>.isPresented(for: $router.launchProblem),
                presenting: router.launchProblem
            ) { problem in
                Button("lc.common.ok".loc) { }
                KTroubleAlertButton(message: problem)
                Button("lc.common.copy".loc) {
                    UIPasteboard.general.string = problem
                }
            } message: { problem in
                Text(problem)
            }
            .onChange(of: router.launchProblem) { _, problem in
                if let problem { KTrouble.report(KProblemArea.guess(problem), code: "LAUNCH-CHECK", message: problem) }
            }
            .onChange(of: router.isShowingCrashReport) { _, isShowing in
                if isShowing { KTrouble.reportLaunch(router.crashReport) }
            }
            .certificateImportPresentation(router)
            .sheet(isPresented: $router.isShowingCrashReport) {
                LaunchErrorReportView(report: router.crashReport)
            }
            .task {
                // Kestrel OS: before the launch checks, which clear the last error.
                if #available(iOS 26.0, *) { KProblemStore.shared.start() }
                await router.start(in: sceneDelegate.window?.windowScene)
                // Kestrel OS: after a store inside Kestrel relaunches it, the
                // window starts already active, so the phase change below
                // never fires. Take a waiting request here as well.
                takePendingZeusLink()
            }
            .onChange(of: scenePhase, scenePhaseChanged(from:to:))
            .onReceive(NotificationCenter.default.publisher(for: UIScene.didDisconnectNotification)) { notification in
                if let scene = notification.object as? UIScene {
                    router.sceneDidDisconnect(scene)
                }
            }
            .onOpenURL { url in
                // Kestrel OS: links and files for zContainer bring it to the front.
                if #available(iOS 26.0, *) { KestrelBridge.shared.openContainer() }
                if let route = router.dispatchURL(url) {
                    onRoute(route)
                }
            }
    }

    /// Tells the router the window came to the front, stopped being the
    /// active one, as when the person starts switching to Zeus, or went to
    /// the background. The list of apps is written both of those times, so
    /// Zeus, which reads it as it becomes active, finds what zContainer holds
    /// now. Passing through inactive on the way back changes nothing. When
    /// coming to the front takes requests Zeus left, `onRoute` hears them
    /// before they're taken, as it hears a link from Zeus.
    /// Takes a Zeus link that a store running inside Kestrel left for the
    /// Home Screen (Kestrel OS), as if the link had just come in.
    private func takePendingZeusLink() {
        let shared = LCUtils.appGroupUserDefault
        guard let text = shared.string(forKey: "KestrelPendingZeusURL") else { return }
        shared.removeObject(forKey: "KestrelPendingZeusURL")
        if let url = URL(string: text), let route = router.dispatchURL(url) {
            onRoute(route)
        }
    }

    private func scenePhaseChanged(from oldPhase: ScenePhase, to newPhase: ScenePhase) {
        switch newPhase {
        case .active:
            // Kestrel OS 4.4.1: a Zeus link a store sent from inside
            // Kestrel (SourceBox) is taken here, as if it came in now.
            takePendingZeusLink()
            // Recovery validation (2.0.0.6): clean up multitask
            // windows whose guest died while we were backgrounded.
            MultitaskDockManager.shared.patrolDeadWindows()
            Task {
                await router.sceneBecameActive(onRoute: onRoute)
            }
        case .inactive where oldPhase == .active, .background:
            router.sceneEnteredBackground()
        default:
            break
        }
    }
}

extension View {
    /// Makes this view the main window's root for the router. Apply it once.
    func homeRouting(_ router: HomeRouter, onRoute: @escaping @MainActor (HomeRoute) -> Void = { _ in }) -> some View {
        modifier(HomeRouting(router: router, onRoute: onRoute))
    }
}
