import Foundation

/// A color as plain numbers from 0 to 1, so it can be saved, shared and
/// checked for contrast.
struct KRGB: Codable, Hashable {
    var red: Double
    var green: Double
    var blue: Double

    init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = min(1, max(0, red))
        self.green = min(1, max(0, green))
        self.blue = min(1, max(0, blue))
    }

    /// From "#4488FF", "4488ff" or the short "48F".
    init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        if text.count == 3 { text = text.map { "\($0)\($0)" }.joined() }
        guard text.count == 6, text.allSatisfy(\.isHexDigit), let value = UInt32(text, radix: 16) else { return nil }
        self.init(Double((value >> 16) & 255) / 255, Double((value >> 8) & 255) / 255, Double(value & 255) / 255)
    }

    /// `hue`, `saturation` and `brightness` from 0 to 1. Hues past either end wrap.
    init(hue: Double, saturation: Double, brightness: Double) {
        let h = (hue - hue.rounded(.down)) * 6
        let s = min(1, max(0, saturation)), v = min(1, max(0, brightness))
        let part = h - h.rounded(.down)
        let p = v * (1 - s), q = v * (1 - s * part), t = v * (1 - s * (1 - part))
        switch Int(h) % 6 {
        case 0: self.init(v, t, p)
        case 1: self.init(q, v, p)
        case 2: self.init(p, v, t)
        case 3: self.init(p, q, v)
        case 4: self.init(t, p, v)
        default: self.init(v, p, q)
        }
    }

    var hex: String {
        [red, green, blue].map { value in
            let text = String(Int((value * 255).rounded()), radix: 16, uppercase: true)
            return text.count == 1 ? "0" + text : text
        }.joined()
    }

    var hsb: (hue: Double, saturation: Double, brightness: Double) {
        let top = max(red, green, blue), low = min(red, green, blue), span = top - low
        guard span > 0 else { return (0, 0, top) }
        let hue: Double
        if top == red {
            hue = (green - blue) / span + (green < blue ? 6 : 0)
        } else if top == green {
            hue = (blue - red) / span + 2
        } else {
            hue = (red - green) / span + 4
        }
        return (hue / 6, span / top, top)
    }

    func mixed(with other: KRGB, by amount: Double) -> KRGB {
        KRGB(red + (other.red - red) * amount, green + (other.green - green) * amount, blue + (other.blue - blue) * amount)
    }

    /// How light it looks, 0 to 1, as WCAG measures it.
    var luminance: Double {
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// WCAG contrast, from 1 (the same) to 21 (black on white).
    func contrast(with other: KRGB) -> Double {
        let a = luminance, b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    static let white = KRGB(1, 1, 1)
    static let black = KRGB(0, 0, 0)

    /// The same color made darker or lighter, only as much as it needs, until
    /// text in it can be read on a light or dark page.
    func readable(onDark dark: Bool, contrast wanted: Double = 3) -> KRGB {
        let page = dark ? KRGB(0.11, 0.11, 0.12) : KRGB(0.96, 0.96, 0.97)
        var color = self
        var steps = 0
        while color.contrast(with: page) < wanted, steps < 40 {
            color = color.mixed(with: dark ? .white : .black, by: 0.06)
            steps += 1
        }
        return color
    }

    /// Colors that go well with this one.
    var companions: [(name: String, color: KRGB)] {
        let (h, s, b) = hsb
        func turned(_ degrees: Double) -> KRGB { KRGB(hue: h + degrees / 360, saturation: s, brightness: b) }
        return [("Neighbor", turned(30)), ("Other Neighbor", turned(-30)), ("Opposite", turned(180)), ("Third", turned(120)), ("Other Third", turned(240))]
    }
}
