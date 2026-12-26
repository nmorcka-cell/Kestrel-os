import SwiftUI

/// One saved lock screen: its clock, words, widgets, buttons and wallpaper.
@available(iOS 26.0, *)
struct KLockLook: Codable, Identifiable, Equatable {
    static let dimKey = "os.lockDim"
    static let blurKey = "os.lockBlur"
    static let scaleKey = "os.lockClockScale"
    static let messageKey = "os.lockMessage"
    static let dateKey = "os.lockDateStyle"
    static let leftKey = "os.lockLeft"
    static let rightKey = "os.lockRight"
    static let customColorKey = "os.lockCustomColor"

    var id = UUID()
    var font = 0
    var color = 0
    var customColor = "FFFFFF"
    var style = 0
    var scale = 1.0
    var isLow = false
    var dateStyle = 0
    var message = ""
    var widgets = "weather,battery,nextAlarm"
    var left = KControl.flashlight.rawValue
    var right = KControl.camera.rawValue
    var dim = 0.0
    var blur = 0.0
    var wallpaper = 0
    /// The theme colors, when the wallpaper comes from a theme.
    var themeWall: Data?

    /// The lock screen as it is set now.
    static func current() -> KLockLook {
        let d = UserDefaults.standard
        var look = KLockLook()
        look.font = d.integer(forKey: SettingsKey.lockFont)
        look.color = d.integer(forKey: SettingsKey.lockColor)
        look.customColor = d.string(forKey: customColorKey) ?? "FFFFFF"
        look.style = d.integer(forKey: SettingsKey.lockClock)
        look.scale = d.object(forKey: scaleKey) as? Double ?? 1
        look.isLow = d.bool(forKey: SettingsKey.lockClockTop)
        look.dateStyle = d.integer(forKey: dateKey)
        look.message = d.string(forKey: messageKey) ?? ""
        look.widgets = d.string(forKey: SettingsKey.lockWidgets) ?? look.widgets
        look.left = d.string(forKey: leftKey) ?? look.left
        look.right = d.string(forKey: rightKey) ?? look.right
        look.dim = d.double(forKey: dimKey)
        look.blur = d.double(forKey: blurKey)
        look.wallpaper = d.integer(forKey: SettingsKey.wallpaper)
        look.themeWall = look.wallpaper == KTheme.themeWallpaper ? d.data(forKey: KTheme.wallKey) : nil
        return look
    }

    func putOn() {
        let d = UserDefaults.standard
        d.set(font, forKey: SettingsKey.lockFont)
        d.set(customColor, forKey: Self.customColorKey)
        d.set(color, forKey: SettingsKey.lockColor)
        d.set(style, forKey: SettingsKey.lockClock)
        d.set(scale, forKey: Self.scaleKey)
        d.set(isLow, forKey: SettingsKey.lockClockTop)
        d.set(dateStyle, forKey: Self.dateKey)
        d.set(message, forKey: Self.messageKey)
        d.set(widgets, forKey: SettingsKey.lockWidgets)
        d.set(left, forKey: Self.leftKey)
        d.set(right, forKey: Self.rightKey)
        d.set(dim, forKey: Self.dimKey)
        d.set(blur, forKey: Self.blurKey)
        if let themeWall { d.set(themeWall, forKey: KTheme.wallKey) }
        d.set(wallpaper, forKey: SettingsKey.wallpaper)
    }

    var wall: Wallpaper {
        if wallpaper == KTheme.themeWallpaper, let themeWall,
           let theme = try? JSONDecoder().decode(KTheme.self, from: themeWall) { return theme.wallpaper }
        return Theme.wallpaper(wallpaper < -1 ? wallpaper : max(0, wallpaper))
    }
}

/// The lock screens the person saved.
@available(iOS 26.0, *)
@MainActor
final class KLockLookStore: ObservableObject {
    static let shared = KLockLookStore()
    @Published private(set) var looks: [KLockLook]

    private init() { looks = KStore.load([KLockLook].self, from: "lock-screens.json") ?? [] }

    func add(_ look: KLockLook) {
        var copy = look
        copy.id = UUID()
        withAnimation(.snappy) { looks.append(copy) }
        save()
    }

    func delete(_ look: KLockLook) {
        withAnimation(.snappy) { looks.removeAll { $0.id == look.id } }
        save()
    }

    private func save() { KStore.save(looks, to: "lock-screens.json") }
}

/// Text for a color kept in settings, like "FF8040".
enum KHex {
    static func color(_ text: String) -> Color {
        guard text.count == 6, let value = Int(text, radix: 16) else { return .white }
        return Color(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }

    @available(iOS 17.0, *)
    static func text(_ color: Color, in environment: EnvironmentValues) -> String {
        let c = color.resolve(in: environment)
        let parts = [c.red, c.green, c.blue].map { Int((min(1, max(0, $0)) * 255).rounded()) }
        return parts.map { part in
            let digits = String(part, radix: 16, uppercase: true)
            return digits.count == 1 ? "0" + digits : digits
        }.joined()
    }
}
