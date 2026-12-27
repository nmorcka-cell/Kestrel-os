//  From the original zContainer (Zeus team, GNU AGPL v3.0), put back for Kestrel OS on 2026-12-27.
//
//  HomeLaunchZoom.swift
//  LiveContainerSwiftUI
//

import Foundation

/// An app zooming open from its icon, just before zContainer turns into it.
struct HomeLaunchZoom: Identifiable, Equatable {
    /// The icon the app opens from.
    let item: HomeItem
    /// The app opening.
    let app: LCAppModel
    /// The icon's frame on screen, where the zoom starts.
    let iconFrame: CGRect
    /// Tells this zoom from an earlier one of the same app.
    let id = UUID()
}
