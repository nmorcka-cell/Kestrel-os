// Modified for Kestrel OS V2.1 on 2026-12-31.
//  Modified for Kestrel OS on 2026-12-26 (zContainer's own settings and Zeus screens removed).
//
//  JITEnablerType.swift
//  LiveContainerSwiftUI
//

import Foundation

/// What turns on JIT for apps that need it. The raw values are saved, so they
/// never change; 7 was zContainer's default and now means off.
enum JITEnablerType: Int, CaseIterable, Identifiable {
    case off = 7
    case SideJITServer = 0
    case StikJIT = 1
    case JITStreamerEBLegacy = 2
    case StikJITLC = 3
    case StosDebug = 5
    case StosDebugLC = 6
    /// The built-in JIT module (ZCJIT, StikJIT inside zContainer):
    /// no external app to jump to. Present only while the module
    /// is installed and enabled.
    case BuiltIn = 8

    var id: Int {
        rawValue
    }

    /// The tool set in Settings, or off when none was chosen.
    static var current: JITEnablerType {
        let defaults = LCUtils.appGroupUserDefault
        guard defaults.object(forKey: storageKey) != nil else {
            return .off
        }
        let requested = JITEnablerType(rawValue: defaults.integer(forKey: storageKey)) ?? .off
        return requested == .BuiltIn && !ZCJITModule.hasHelper ? .off : requested
    }

    /// The app group defaults key the choice is saved under.
    static let storageKey = "LCJITEnablerType"

    /// The tool's name.
    var displayName: String {
        switch self {
        case .off: "Off"
        case .StikJIT: "StikDebug"
        case .StikJITLC: "StikDebug (Inside Kestrel OS)"
        case .StosDebug: "StosDebug"
        case .StosDebugLC: "StosDebug (Inside Kestrel OS)"
        case .JITStreamerEBLegacy: "JitStreamer-EB (Relaunch)"
        case .SideJITServer: "SideJITServer/JITStreamer 2.0"
        case .BuiltIn: "StikJIT"
        }
    }

    /// Whether zContainer reaches the tool at an address typed into Settings.
    var needsServerAddress: Bool {
        self == .SideJITServer || self == .JITStreamerEBLegacy
    }

    /// An example of the address the tool listens at, as the address field's
    /// placeholder.
    var addressPlaceholder: String {
        self == .SideJITServer ? "http://x.x.x.x:8080" : "http://[fd00::]:9172"
    }
}
