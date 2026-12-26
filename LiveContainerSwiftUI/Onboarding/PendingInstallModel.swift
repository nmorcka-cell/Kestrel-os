//  Modified for Kestrel OS on 2026-12-26 (zContainer's own settings and Zeus screens removed).
//
//  PendingInstallModel.swift
//  LiveContainerSwiftUI
//

import SwiftUI

/// Holds the queue of apps on their way in: links that arrive while another
/// app installs, and apps a store such as SourceBox hands over.
@MainActor
@Observable
final class PendingInstallModel {
    let pendingInstalls: PendingInstallQueue

    init(coordinator: AppLaunchCoordinator) {
        pendingInstalls = PendingInstallQueue(coordinator: coordinator, holdsForOnboarding: false)
    }

    /// Takes an install link while other apps are still coming in or
    /// installing, so it waits its turn. Returns false for any other link,
    /// which AppLaunchCoordinator handles as usual.
    func takeLink(_ link: AppLink, whileInstalling: Bool) -> Bool {
        guard case let .install(address, silent, terminateRunning) = link,
              pendingInstalls.hasUnfinishedItems || whileInstalling else {
            return false
        }
        return pendingInstalls.receive(address: address, silent: silent, terminateRunning: terminateRunning)
    }
}
