import Foundation

/// Every color Kestrel OS lets you change, in one piece that can be saved and
/// shared.
struct KPalette: Codable, Equatable, Identifiable {
    enum Mode: Int, Codable, CaseIterable, Identifiable {
        case perApp, single
        var id: Int { rawValue }
        var name: String { self == .perApp ? "Each App Its Own" : "One Color Everywhere" }
    }

    enum Backdrop: Int, Codable, CaseIterable, Identifiable {
        case mesh, gradient, solid, off
        var id: Int { rawValue }
        var name: String {
            switch self {
            case .mesh: "Mesh"
            case .gradient: "Gradient"
            case .solid: "Solid"
            case .off: "None"
            }
        }
    }

    enum Buttons: Int, Codable, CaseIterable, Identifiable {
        case classic, accent, gray, custom
        var id: Int { rawValue }
        var name: String {
            switch self {
            case .classic: "Red, Yellow, Green"
            case .accent: "Accent Color"
            case .gray: "Gray"
            case .custom: "My Own"
            }
        }
    }

    var id = UUID().uuidString
    var name = "My Colors"
    var accent = KRGB(0.24, 0.56, 0.98)
    /// The second color of backdrops. None makes one from the accent.
    var second: KRGB?
    var mode = Mode.perApp
    /// Colors picked for single apps, by app id.
    var apps: [String: KRGB] = [:]
    var backdrop = Backdrop.mesh
    /// 1 is Kestrel's usual amount of color.
    var strength = 1.0
    var buttons = Buttons.classic
    var closeButton = KRGB(1, 0.27, 0.23)
    var smallButton = KRGB(1, 0.8, 0)
    var fullButton = KRGB(0.2, 0.78, 0.35)
    /// How much of the accent is in cards, from 0 to 1.
    var cardTint = 0.0
    /// How solid cards are. 1 is Kestrel's usual.
    var cardOpacity = 1.0
    /// The thin line around windows. None is the usual white.
    var windowEdge: KRGB?
    /// Around Kestrel Island. None is the usual thin line.
    var islandEdge: KRGB?
    /// Text and symbols in the status bar. None is the usual.
    var statusBar: KRGB?

    init() {}

    init(name: String, accent: KRGB, second: KRGB? = nil, mode: Mode = .single, backdrop: Backdrop = .mesh, strength: Double = 1, buttons: Buttons = .classic, cardTint: Double = 0) {
        id = "preset." + name
        self.name = name
        self.accent = accent
        self.second = second
        self.mode = mode
        self.backdrop = backdrop
        self.strength = strength
        self.buttons = buttons
        self.cardTint = cardTint
    }

    /// Missing parts keep their usual value, so older palettes still open.
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        func read<T: Decodable>(_ key: CodingKeys, _ usual: T) -> T { ((try? box.decodeIfPresent(T.self, forKey: key)) ?? nil) ?? usual }
        id = read(.id, id)
        name = String(read(.name, name).prefix(40))
        accent = read(.accent, accent)
        second = read(.second, second)
        mode = read(.mode, mode)
        apps = read(.apps, apps)
        backdrop = read(.backdrop, backdrop)
        strength = min(2, max(0, read(.strength, strength)))
        buttons = read(.buttons, buttons)
        closeButton = read(.closeButton, closeButton)
        smallButton = read(.smallButton, smallButton)
        fullButton = read(.fullButton, fullButton)
        cardTint = min(1, max(0, read(.cardTint, cardTint)))
        cardOpacity = min(1.25, max(0.2, read(.cardOpacity, cardOpacity)))
        windowEdge = read(.windowEdge, windowEdge)
        islandEdge = read(.islandEdge, islandEdge)
        statusBar = read(.statusBar, statusBar)
    }

    // MARK: Colors of one app

    /// The two colors of an app. `usual` is what Kestrel gives it.
    func colors(for app: String, usual: (KRGB, KRGB)) -> (KRGB, KRGB) {
        if let own = apps[app] { return (own, Self.partner(of: own)) }
        guard mode == .single else { return usual }
        return (accent, second ?? Self.partner(of: accent))
    }

    static func partner(of color: KRGB) -> KRGB {
        let (h, s, b) = color.hsb
        return KRGB(hue: h + 0.09, saturation: s, brightness: b * 0.8)
    }

    // MARK: Sharing

    private static let prefix = "KESTREL1-"

    /// A code with the whole palette, to send to someone.
    var shareCode: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(self) else { return "" }
        return Self.prefix + data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    init?(shareCode: String) {
        let text = shareCode.components(separatedBy: .whitespacesAndNewlines).joined()
        guard text.hasPrefix(Self.prefix), text.count < 20_000 else { return nil }
        var body = String(text.dropFirst(Self.prefix.count)).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while body.count % 4 != 0 { body += "=" }
        guard let data = Data(base64Encoded: body), var palette = try? JSONDecoder().decode(KPalette.self, from: data) else { return nil }
        palette.id = UUID().uuidString
        self = palette
    }

    // MARK: Ready-made and random

    static let presets: [KPalette] = [
        KPalette(name: "Kestrel", accent: KRGB(0.24, 0.56, 0.98), mode: .perApp),
        KPalette(name: "Lagoon", accent: KRGB(0.05, 0.62, 0.66), second: KRGB(0.13, 0.36, 0.78)),
        KPalette(name: "Campfire", accent: KRGB(0.93, 0.41, 0.16), second: KRGB(0.62, 0.12, 0.27)),
        KPalette(name: "Orchid", accent: KRGB(0.72, 0.33, 0.86), second: KRGB(0.94, 0.42, 0.62)),
        KPalette(name: "Fern", accent: KRGB(0.20, 0.60, 0.33), second: KRGB(0.62, 0.72, 0.20)),
        KPalette(name: "Bubblegum", accent: KRGB(0.96, 0.36, 0.62), second: KRGB(0.45, 0.66, 1.0), strength: 1.3),
        KPalette(name: "Honey", accent: KRGB(0.90, 0.62, 0.08), second: KRGB(0.85, 0.36, 0.12)),
        KPalette(name: "Midnight", accent: KRGB(0.36, 0.42, 0.95), second: KRGB(0.12, 0.14, 0.40), strength: 1.4, buttons: .accent),
        KPalette(name: "Slate", accent: KRGB(0.40, 0.47, 0.55), second: KRGB(0.25, 0.29, 0.35), backdrop: .solid, strength: 0.6, buttons: .gray)
    ]

    static func random(using generator: inout some RandomNumberGenerator) -> KPalette {
        let hue = Double.random(in: 0..<1, using: &generator)
        let turn = [0.08, -0.08, 0.33, 0.5].randomElement(using: &generator) ?? 0.08
        let accent = KRGB(hue: hue, saturation: .random(in: 0.55...0.9, using: &generator), brightness: .random(in: 0.7...0.98, using: &generator))
        let second = KRGB(hue: hue + turn, saturation: .random(in: 0.5...0.85, using: &generator), brightness: .random(in: 0.45...0.9, using: &generator))
        return KPalette(name: "Surprise", accent: accent, second: second, strength: .random(in: 0.8...1.4, using: &generator))
    }
}
