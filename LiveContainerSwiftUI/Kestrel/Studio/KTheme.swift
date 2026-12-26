import SwiftUI

/// A whole Kestrel OS look: wallpaper, motion, colors, icons and lock screen.
@available(iOS 26.0, *)
struct KTheme: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var name: String
    /// First color, second color and highlight, each as red, green, blue.
    var first: [Double]
    var second: [Double]
    var glow: [Double]
    var wallStyle: Int
    var isAnimated = true
    /// 0.5 is calm, 1 normal, 2 lively.
    var speed = 1.0
    var accent = 0
    var iconStyle = 0
    var iconShape = 0
    var glassLook = 0
    /// 0 automatic, 1 light, 2 dark.
    var appearance = 0
    var lockFont = 0
    var lockColor = 0
    /// Set when the look uses the person's photo or another wallpaper that
    /// isn't made of the colors above.
    var wallpaperIndex: Int?

    static let themeWallpaper = -3
    static let wallKey = "studio.themeWall"
    static let animatedKey = "studio.liveWallpaper"
    static let speedKey = "studio.liveSpeed"
    static let activeKey = "studio.activeTheme"

    var wallpaper: Wallpaper {
        if let wallpaperIndex, wallpaperIndex != Self.themeWallpaper { return Theme.wallpaper(wallpaperIndex) }
        return Wallpaper(name: name, colors: [Self.color(first), Self.color(second)], glow: Self.color(glow),
                         style: WallStyle(rawValue: wallStyle) ?? .glow)
    }

    static func color(_ parts: [Double]) -> Color {
        parts.count == 3 ? Color(red: parts[0], green: parts[1], blue: parts[2]) : .gray
    }

    /// The theme whose colors the wallpaper is drawn from now.
    static var wallpaperTheme: KTheme? {
        guard let data = UserDefaults.standard.data(forKey: wallKey) else { return nil }
        return try? JSONDecoder().decode(KTheme.self, from: data)
    }

    /// The look in use now, to save it or come back to it.
    static func current(named name: String) -> KTheme {
        let d = UserDefaults.standard
        let index = d.integer(forKey: SettingsKey.wallpaper)
        var theme = index == themeWallpaper ? (wallpaperTheme ?? presets[0]) : presets[0]
        theme.id = UUID().uuidString
        theme.name = name
        theme.wallpaperIndex = index == themeWallpaper ? nil : index
        theme.isAnimated = d.bool(forKey: animatedKey)
        theme.speed = d.object(forKey: speedKey) as? Double ?? 1
        theme.accent = d.integer(forKey: SettingsKey.accent)
        theme.iconStyle = d.integer(forKey: SettingsKey.iconStyle)
        theme.iconShape = d.integer(forKey: KStudio.shapeKey)
        theme.glassLook = d.integer(forKey: SettingsKey.glassLook)
        theme.appearance = d.integer(forKey: SettingsKey.appearance)
        theme.lockFont = d.integer(forKey: SettingsKey.lockFont)
        theme.lockColor = d.integer(forKey: SettingsKey.lockColor)
        return theme
    }

    /// Kestrel's own themes. All original.
    static let presets: [KTheme] = [
        KTheme(id: "dawn", name: "Kestrel Dawn", first: [0.13, 0.20, 0.52], second: [0.98, 0.55, 0.38], glow: [1.0, 0.86, 0.55], wallStyle: WallStyle.horizon.rawValue, accent: 3, lockFont: 0, lockColor: 1),
        KTheme(id: "thermal", name: "Thermal", first: [0.05, 0.28, 0.62], second: [0.32, 0.78, 0.95], glow: [0.95, 0.98, 1.0], wallStyle: WallStyle.mesh.rawValue, accent: 0, glassLook: 1, lockFont: 5),
        KTheme(id: "aurora", name: "Night Aurora", first: [0.01, 0.03, 0.10], second: [0.05, 0.16, 0.28], glow: [0.25, 0.98, 0.68], wallStyle: WallStyle.aurora.rawValue, accent: 4, iconStyle: 1, appearance: 2, lockFont: 6, lockColor: 4),
        KTheme(id: "ember", name: "Ember", first: [0.16, 0.03, 0.05], second: [0.74, 0.20, 0.10], glow: [1.0, 0.62, 0.20], wallStyle: WallStyle.waves.rawValue, accent: 3, iconStyle: 1, appearance: 2, lockFont: 7, lockColor: 1),
        KTheme(id: "tidepool", name: "Tidepool", first: [0.02, 0.24, 0.32], second: [0.10, 0.66, 0.66], glow: [0.75, 1.0, 0.90], wallStyle: WallStyle.waves.rawValue, speed: 0.7, accent: 5, lockFont: 0, lockColor: 2),
        KTheme(id: "nocturne", name: "Nocturne", first: [0.07, 0.05, 0.20], second: [0.40, 0.20, 0.62], glow: [0.96, 0.55, 0.85], wallStyle: WallStyle.glow.rawValue, accent: 1, iconStyle: 3, appearance: 2, lockFont: 2, lockColor: 3),
        KTheme(id: "sorbet", name: "Sorbet", first: [1.0, 0.72, 0.62], second: [0.98, 0.46, 0.62], glow: [1.0, 0.94, 0.72], wallStyle: WallStyle.mesh.rawValue, accent: 2, iconShape: 3, appearance: 1, lockFont: 0),
        KTheme(id: "graphite", name: "Graphite", first: [0.06, 0.07, 0.09], second: [0.26, 0.29, 0.34], glow: [0.62, 0.70, 0.82], wallStyle: WallStyle.rings.rawValue, speed: 0.6, accent: 0, iconStyle: 5, appearance: 2, lockFont: 3),
        KTheme(id: "meadow", name: "Meadow", first: [0.30, 0.62, 0.92], second: [0.42, 0.74, 0.38], glow: [1.0, 0.95, 0.62], wallStyle: WallStyle.waves.rawValue, accent: 4, appearance: 1, lockFont: 0)
    ]
}

/// Keeps the person's own themes and puts themes on.
@available(iOS 26.0, *)
@MainActor
final class KThemeStore: ObservableObject {
    static let shared = KThemeStore()

    @Published private(set) var mine: [KTheme] = []
    /// The look before the last theme went on, for Undo.
    @Published private(set) var previous: KTheme?

    private init() {
        mine = KStore.load([KTheme].self, from: "themes.json") ?? []
    }

    func save(_ theme: KTheme) {
        if let index = mine.firstIndex(where: { $0.id == theme.id }) {
            mine[index] = theme
        } else {
            mine.append(theme)
        }
        KStore.save(mine, to: "themes.json")
    }

    func delete(_ theme: KTheme) {
        mine.removeAll { $0.id == theme.id }
        KStore.save(mine, to: "themes.json")
    }

    func apply(_ theme: KTheme) async {
        previous = KTheme.current(named: "Previous Look")
        await putOn(theme)
    }

    func undo() async {
        guard let last = previous else { return }
        previous = nil
        await putOn(last)
    }

    private func putOn(_ theme: KTheme) async {
        let d = UserDefaults.standard
        withAnimation(.easeInOut(duration: 0.5)) {
            if theme.wallpaperIndex == nil, let data = try? JSONEncoder().encode(theme) {
                d.set(data, forKey: KTheme.wallKey)
            }
            d.set(theme.wallpaperIndex ?? KTheme.themeWallpaper, forKey: SettingsKey.wallpaper)
            d.set(theme.isAnimated, forKey: KTheme.animatedKey)
            d.set(theme.speed, forKey: KTheme.speedKey)
            d.set(theme.accent, forKey: SettingsKey.accent)
            d.set(theme.iconStyle, forKey: SettingsKey.iconStyle)
            d.set(theme.iconShape, forKey: KStudio.shapeKey)
            d.set(theme.glassLook, forKey: SettingsKey.glassLook)
            d.set(theme.appearance, forKey: SettingsKey.appearance)
            d.set(theme.lockFont, forKey: SettingsKey.lockFont)
            d.set(theme.lockColor, forKey: SettingsKey.lockColor)
            d.set(theme.id, forKey: KTheme.activeKey)
            KStudio.bump()
        }
        // The Home Screen keeps its own still picture; the live one is drawn
        // over it, so the still one is what shows whenever motion is off.
        guard d.object(forKey: "os.wallpaperFollowsHome") as? Bool ?? true,
              let setter = KestrelBridge.shared.setHomeWallpaper else { return }
        let index = theme.wallpaperIndex ?? KTheme.themeWallpaper
        let data = index == -1 ? KWallpaperPhoto.image?.jpegData(compressionQuality: 0.92) : KWallpaperRender.png(index: index)
        if let data { _ = await setter(data) }
    }
}
