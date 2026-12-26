import SwiftUI

/// One app in the App Library: Kestrel's own or one installed from an .ipa.
@available(iOS 26.0, *)
struct KLibraryApp: Identifiable {
    enum Kind {
        case kestrel(AppID)
        case installed(LCAppModel)
    }

    let id: String
    let name: String
    let category: String
    let added: Date?
    let kind: Kind
}

/// A folder of the App Library.
@available(iOS 26.0, *)
struct KLibraryFolder: Identifiable {
    let name: String
    let apps: [KLibraryApp]

    var id: String { name }
}

/// Builds the App Library's list and folders from what is really installed.
@available(iOS 26.0, *)
@MainActor
enum KAppLibrary {
    /// Folder names for the category an app declares in its Info.plist.
    private static let storeCategories: [String: String] = [
        "business": "Productivity", "developer-tools": "Productivity", "productivity": "Productivity", "finance": "Productivity",
        "education": "Reading & Learning", "reference": "Reading & Learning", "news": "Reading & Learning", "books": "Reading & Learning", "magazines": "Reading & Learning",
        "entertainment": "Entertainment", "music": "Entertainment", "video": "Entertainment", "sports": "Entertainment",
        "graphics-design": "Creativity", "photography": "Creativity",
        "social-networking": "Social", "lifestyle": "Lifestyle", "healthcare-fitness": "Lifestyle", "medical": "Lifestyle", "food-drink": "Lifestyle", "shopping": "Lifestyle", "travel": "Lifestyle", "navigation": "Lifestyle", "weather": "Lifestyle",
        "utilities": "Utilities"
    ]

    /// An app's folder and install date, read from disk once per app folder.
    private static var details: [String: (category: String, added: Date?)] = [:]

    static func apps(installed: [LCAppModel]) -> [KLibraryApp] {
        let kestrel = AppID.allCases.filter { $0 != .apps && $0 != .library }.map {
            KLibraryApp(id: "kestrel." + $0.rawValue, name: $0.name, category: $0.category, added: nil, kind: .kestrel($0))
        }
        let guests = installed.map { app in
            let path = app.appInfo.bundlePath() ?? app.bundleIdentifier
            let detail = details(for: app, path: path)
            return KLibraryApp(id: path, name: app.displayName, category: detail.category, added: detail.added, kind: .installed(app))
        }
        return (kestrel + guests).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func folders(of apps: [KLibraryApp], recents: [AppID]) -> [KLibraryFolder] {
        var folders: [KLibraryFolder] = []
        let suggested = recents.compactMap { recent in apps.first { $0.id == "kestrel." + recent.rawValue } }
        if !suggested.isEmpty {
            folders.append(KLibraryFolder(name: "Suggestions", apps: Array(suggested.prefix(8))))
        }
        let newest = apps.filter { $0.added != nil }.sorted { ($0.added ?? .distantPast) > ($1.added ?? .distantPast) }
        if !newest.isEmpty {
            folders.append(KLibraryFolder(name: "Recently Added", apps: Array(newest.prefix(12))))
        }
        let groups = Dictionary(grouping: apps, by: \.category)
        folders += groups.keys.sorted().map { KLibraryFolder(name: $0, apps: groups[$0] ?? []) }
        return folders
    }

    private static func details(for app: LCAppModel, path: String) -> (category: String, added: Date?) {
        if let known = details[path] { return known }
        let raw = (app.appInfo.info()?["LSApplicationCategoryType"] as? String ?? "")
            .replacing("public.app-category.", with: "")
        let category: String
        if raw.contains("games") {
            category = "Games"
        } else {
            category = storeCategories[raw] ?? "Other Apps"
        }
        let added = (try? FileManager.default.attributesOfItem(atPath: path))?[.creationDate] as? Date
        details[path] = (category, added)
        return (category, added)
    }
}
