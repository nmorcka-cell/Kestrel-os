//  Modified for Kestrel OS on 2026-12-26 (zContainer's own settings and Zeus screens removed).
//
//  EngineSetupCheck.swift
//  LiveContainerSwiftUI
//

import Foundation

/// One part of zContainer's setup that Check Setup looks at: what Zeus has to
/// give zContainer when it signs it for the apps inside to work.
enum EngineSetupCheck: CaseIterable, Hashable {
    /// The app group, which shared apps, the share sheet, the Launch App
    /// shortcut and updates from Zeus need.
    case sharedStorage
    /// The keychain groups, one per container, which keep each container's
    /// sign-ins apart.
    case separateLogins
    /// Signing a test library with the certificate and checking that iOS
    /// accepts it, as it has to for the apps inside to open without JIT.
    case signing
}
