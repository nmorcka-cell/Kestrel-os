import SwiftUI

/// The colors in use, and the ones you saved.
@available(iOS 26.0, *)
final class KPaletteStore: ObservableObject {
    static let shared = KPaletteStore()
    /// The accent setting's value when the color is one of your own.
    static let customAccent = -1
    private static let key = "studio.palette"

    @Published private(set) var palette: KPalette
    @Published private(set) var saved: [KPalette]
    /// The colors before the last big change, for Undo.
    @Published private(set) var previous: KPalette?

    private init() {
        let data = UserDefaults.standard.data(forKey: Self.key)
        palette = data.flatMap { try? JSONDecoder().decode(KPalette.self, from: $0) } ?? KPalette.presets[0]
        saved = KStore.load([KPalette].self, from: "palettes.json") ?? []
    }

    /// Reads the saved colors again, after a backup is restored.
    func reload() {
        guard let data = UserDefaults.standard.data(forKey: Self.key), let stored = try? JSONDecoder().decode(KPalette.self, from: data) else { return }
        palette = stored
    }

    /// One small change, like moving a slider.
    func edit(_ change: (inout KPalette) -> Void) {
        var next = palette
        change(&next)
        guard next != palette else { return }
        palette = next
        if let data = try? JSONEncoder().encode(next) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    /// A color of your own as the accent, everywhere Kestrel uses it.
    func setAccent(_ color: KRGB) {
        edit { $0.accent = color }
        UserDefaults.standard.set(Self.customAccent, forKey: SettingsKey.accent)
    }

    /// One of the six ready-made accents.
    func pickAccent(_ index: Int) {
        edit { $0.accent = KRGB(Theme.accents[index].color) }
        UserDefaults.standard.set(index, forKey: SettingsKey.accent)
    }

    /// Puts on a whole palette.
    func use(_ next: KPalette) {
        let before = palette
        withAnimation(.smooth(duration: 0.4)) {
            edit { $0 = next }
            UserDefaults.standard.set(Self.customAccent, forKey: SettingsKey.accent)
        }
        previous = before
    }

    func undo() {
        guard let last = previous else { return }
        use(last)
        previous = nil
    }

    func save(named name: String) {
        var copy = palette
        copy.id = UUID().uuidString
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.name = clean.isEmpty ? "My Colors" : String(clean.prefix(40))
        saved.append(copy)
        KStore.save(saved, to: "palettes.json")
    }

    func delete(_ palette: KPalette) {
        saved.removeAll { $0.id == palette.id }
        KStore.save(saved, to: "palettes.json")
    }

    /// Colors taken from the wallpaper in use.
    func matchWallpaper() {
        let index = UserDefaults.standard.integer(forKey: SettingsKey.wallpaper)
        var next = palette
        next.name = "From My Wallpaper"
        next.mode = .single
        if index == -1, let average = KWallpaperPhoto.image.flatMap(KRGB.init(averageOf:)) {
            // A photo's average is dull, so it gets some life back.
            let (h, s, b) = average.hsb
            next.accent = KRGB(hue: h, saturation: max(0.5, s), brightness: max(0.6, b))
            next.second = nil
        } else {
            let wall = Theme.wallpaper(index)
            next.accent = KRGB(wall.colors.count > 1 ? wall.colors[1] : wall.colors[0])
            next.second = KRGB(wall.colors[0])
        }
        use(next)
    }
}

@available(iOS 26.0, *)
extension KRGB {
    var color: Color { Color(red: red, green: green, blue: blue) }

    init(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(Double(r), Double(g), Double(b))
    }

    /// A picture's average color, from drawing it one pixel big.
    init?(averageOf image: UIImage) {
        guard let picture = image.cgImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        let drawn = pixel.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(picture, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard drawn else { return nil }
        self.init(Double(pixel[0]) / 255, Double(pixel[1]) / 255, Double(pixel[2]) / 255)
    }
}

@available(iOS 26.0, *)
extension KPalette {
    /// An app's two colors with this palette on.
    func colors(for app: AppID) -> (Color, Color) {
        guard mode == .single || apps[app.rawValue] != nil else {
            return (app.colors[0], app.colors.count > 1 ? app.colors[1] : app.colors[0])
        }
        let pair = colors(for: app.rawValue, usual: (accent, accent))
        return (pair.0.color, pair.1.color)
    }

    /// The color of an app's buttons, always readable.
    func tint(for app: AppID, in scheme: ColorScheme) -> Color {
        guard mode == .single || apps[app.rawValue] != nil else { return app.accent(in: scheme) }
        return colors(for: app.rawValue, usual: (accent, accent)).0.readable(onDark: scheme == .dark).color
    }

    /// The close, minimize and full screen buttons: 0, 1 and 2.
    func windowButton(_ index: Int) -> Color {
        switch buttons {
        case .classic: [Color.red, .yellow, .green][index]
        case .accent: accent.color
        case .gray: .gray
        case .custom: [closeButton, smallButton, fullButton][index].color
        }
    }
}
