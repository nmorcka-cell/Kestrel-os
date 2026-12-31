// Modified for Kestrel OS V2 on 2026-12-31.
//
//  KestrelHomeApps.swift
//  Kestrel OS
//
//  Kestrel OS's own apps and widgets as items on zContainer's Home Screen,
//  which is Kestrel OS's real home screen since 4.0. Not marked for iOS 26,
//  because zContainer's layout code reads it on every system; the icons and
//  widgets themselves only show on iOS 26 with the Kestrel desktop running.
//

import Foundation

enum KestrelHomeApps {
    /// The Kestrel apps that get an icon on the Home Screen, in the order
    /// they are first placed. "apps" is not one: the Home Screen is the apps.
    static let ids: [String] = [
        "store", "perch", "settings", "files",
        "pixelPad", "iconLab", "sketchPad", "focusRoom", "webApps",
        "photos", "camera", "music", "browser",
        "notes", "reminders", "calendar", "clock", "weather", "calculator",
        "maps", "translate", "assistant", "studio", "journal", "memos",
        "preview", "toolbox", "tinker", "credits", "library", "sign", "arcade"
    ]

    /// Widget kinds Kestrel adds to the Home Screen. A widget item's id is
    /// `k<kind>-2x2-<uuid>` or `k<kind>-4x2-<uuid>`.
    static let widgetKinds: [String] = [
        "clock", "calendar", "weather", "battery", "music", "reminders",
        "notes", "photos", "screentime", "worldclock", "custom"
    ]

    /// Whether Kestrel OS's desktop runs this launch: iOS 26, not in safe
    /// mode, and not a second copy of zContainer.
    static var isEnabled: Bool {
        if #available(iOS 26.0, *) {
            return !KestrelLaunchGuard.safeMode
        }
        return false
    }

    static func isKnown(_ id: String) -> Bool {
        ids.contains(id) || KWebPin.get(id) != nil
    }

    /// Whether a widget item's id is one of Kestrel's.
    static func isKestrelWidget(_ id: String) -> Bool {
        id.hasPrefix("k") && widgetKinds.contains { id.hasPrefix("k\($0)-") }
    }

    /// The kind of a Kestrel widget id, like "clock".
    static func widgetKind(_ id: String) -> String? {
        widgetKinds.first { id.hasPrefix("k\($0)-") }
    }

    static func isWideWidget(_ id: String) -> Bool {
        id.contains("-4x2-")
    }

    // MARK: Icons taken off the Home Screen

    private static let hiddenKey = "kestrel.home.hidden"

    /// Kestrel apps the person removed from the Home Screen. They stay in
    /// Spotlight and the App Library, and Settings can put them back.
    static var hidden: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: hiddenKey) ?? []) }
        set { UserDefaults.standard.set(Array(newValue).sorted(), forKey: hiddenKey) }
    }

    /// The Kestrel apps the layout should hold.
    static var shown: [String] {
        guard isEnabled else { return [] }
        let hiddenNow = hidden
        let items = ids + KWebPin.all().map(\.homeID)
        return items.filter { !hiddenNow.contains($0) }
    }
}
