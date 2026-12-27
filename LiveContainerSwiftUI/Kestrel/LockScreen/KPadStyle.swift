//
//  KPadStyle.swift
//  Kestrel OS
//
//  How the passcode pad, the doodle ink and the pattern dots look.
//
import SwiftUI

@available(iOS 26.0, *)
struct KPadStyle: Codable, Equatable {
    static let key = "os.padStyle"

    enum KeyShape: String, Codable, CaseIterable, Identifiable {
        case circle, square, flower, hexagon, leaf, diamond, none
        var id: String { rawValue }
        var name: String {
            switch self {
            case .circle: return "Circle"
            case .square: return "Square"
            case .flower: return "Flower"
            case .hexagon: return "Hexagon"
            case .leaf: return "Leaf"
            case .diamond: return "Diamond"
            case .none: return "No Shape"
            }
        }
    }

    enum KeyLook: String, Codable, CaseIterable, Identifiable {
        case glass, soft, outline, solid, neon
        var id: String { rawValue }
        var name: String {
            switch self {
            case .glass: return "Glass"
            case .soft: return "Soft"
            case .outline: return "Outline"
            case .solid: return "Solid"
            case .neon: return "Neon"
            }
        }
    }

    enum Layout: String, Codable, CaseIterable, Identifiable {
        case grid, dial, left, right
        var id: String { rawValue }
        var name: String {
            switch self {
            case .grid: return "Middle"
            case .dial: return "Dial"
            case .left: return "Left Thumb"
            case .right: return "Right Thumb"
            }
        }
    }

    enum Dots: String, Codable, CaseIterable, Identifiable {
        case circle, square, heart, star, paw, bolt, hidden
        var id: String { rawValue }
        var name: String {
            switch self {
            case .circle: return "Dots"
            case .square: return "Squares"
            case .heart: return "Hearts"
            case .star: return "Stars"
            case .paw: return "Paws"
            case .bolt: return "Bolts"
            case .hidden: return "Hidden"
            }
        }
        var symbol: String {
            switch self {
            case .circle: return "circle"
            case .square: return "square"
            case .heart: return "heart"
            case .star: return "star"
            case .paw: return "pawprint"
            case .bolt: return "bolt"
            case .hidden: return "eye.slash"
            }
        }
    }

    enum Press: String, Codable, CaseIterable, Identifiable {
        case glow, shrink, pop, spin, none
        var id: String { rawValue }
        var name: String {
            switch self {
            case .glow: return "Glow"
            case .shrink: return "Shrink"
            case .pop: return "Pop"
            case .spin: return "Spin"
            case .none: return "None"
            }
        }
    }

    enum Backdrop: String, Codable, CaseIterable, Identifiable {
        case blur, dim, clear, black
        var id: String { rawValue }
        var name: String {
            switch self {
            case .blur: return "Blurred"
            case .dim: return "Dimmed"
            case .clear: return "Clear"
            case .black: return "Black"
            }
        }
    }

    enum Ink: String, Codable, CaseIterable, Identifiable {
        case marker, glow, rainbow, chalk, dots, hidden
        var id: String { rawValue }
        var name: String {
            switch self {
            case .marker: return "Marker"
            case .glow: return "Glow"
            case .rainbow: return "Rainbow"
            case .chalk: return "Chalk"
            case .dots: return "Dots"
            case .hidden: return "Invisible"
            }
        }
    }

    var shape = KeyShape.circle
    var look = KeyLook.glass
    var layout = Layout.grid
    var color = "FFFFFF"
    var font = 0
    var hasLetters = false
    var dots = Dots.circle
    var press = Press.glow
    var backdrop = Backdrop.blur
    var isShuffled = false
    var size = 1.0
    var title = ""
    var ink = Ink.glow
    var inkColor = "7DF0E0"
    var inkWidth = 9.0

    var tint: Color { KHex.color(color) }
    var inkTint: Color { ink == .rainbow ? .pink : KHex.color(inkColor) }

    static func load() -> KPadStyle {
        guard let data = UserDefaults.standard.data(forKey: key),
              let style = try? JSONDecoder().decode(KPadStyle.self, from: data) else { return KPadStyle() }
        return style
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    /// Ready-made looks. All Kestrel originals.
    static let presets: [(name: String, style: KPadStyle)] = [
        ("Glass", KPadStyle()),
        ("Neon", KPadStyle(look: .neon, color: "4DF3FF", font: 5, press: .pop, backdrop: .black, ink: .glow, inkColor: "FF4DD8")),
        ("Bubblegum", KPadStyle(shape: .flower, look: .solid, color: "FF8FC7", dots: .heart, press: .pop, ink: .marker, inkColor: "FF8FC7", inkWidth: 14)),
        ("Terminal", KPadStyle(shape: .square, look: .outline, color: "54F08A", font: 3, dots: .square, press: .none, backdrop: .black, title: "login:", ink: .dots, inkColor: "54F08A")),
        ("Honey", KPadStyle(shape: .hexagon, look: .solid, color: "FFC23D", font: 7, dots: .bolt, press: .shrink, ink: .marker, inkColor: "FFC23D")),
        ("Forest", KPadStyle(shape: .leaf, look: .soft, color: "A6F29A", font: 2, dots: .paw, press: .spin, ink: .chalk, inkColor: "E9FFE0", inkWidth: 12)),
        ("Dial", KPadStyle(look: .outline, layout: .dial, color: "FFE2A8", font: 5, press: .glow, backdrop: .dim, ink: .rainbow)),
        ("Bare", KPadStyle(shape: .none, look: .soft, color: "FFFFFF", font: 5, dots: .hidden, press: .shrink, backdrop: .clear, size: 1.1, ink: .hidden))
    ]

    /// Draws strokes in the chosen ink.
    func draw(_ strokes: [[CGPoint]], in context: inout GraphicsContext, size: CGSize) {
        guard ink != .hidden else { return }
        var path = Path()
        for stroke in strokes {
            guard let first = stroke.first else { continue }
            path.move(to: first)
            if stroke.count == 1 { path.addLine(to: CGPoint(x: first.x + 0.1, y: first.y)) }
            // Curves through the middles, so quick lines stay smooth.
            for (a, b) in zip(stroke, stroke.dropFirst()) {
                path.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
            }
            if let last = stroke.last, stroke.count > 1 { path.addLine(to: last) }
        }
        let width = CGFloat(inkWidth)
        let round = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        switch ink {
        case .hidden: break
        case .marker:
            context.stroke(path, with: .color(inkTint), style: round)
        case .glow:
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: width))
                layer.stroke(path, with: .color(inkTint), style: StrokeStyle(lineWidth: width * 1.6, lineCap: .round, lineJoin: .round))
            }
            context.stroke(path, with: .color(inkTint), style: round)
            context.stroke(path, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: width * 0.4, lineCap: .round, lineJoin: .round))
        case .rainbow:
            context.stroke(path, with: .linearGradient(Gradient(colors: [.red, .orange, .yellow, .green, .cyan, .blue, .purple, .pink]),
                                                       startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)), style: round)
        case .chalk:
            context.stroke(path, with: .color(inkTint.opacity(0.55)), style: round)
            context.stroke(path, with: .color(inkTint.opacity(0.9)), style: StrokeStyle(lineWidth: width * 0.8, lineCap: .butt, lineJoin: .round, dash: [2, 3]))
        case .dots:
            context.stroke(path, with: .color(inkTint), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: [0.1, width * 1.7]))
        }
    }
}

/// The outline of a key.
@available(iOS 26.0, *)
struct KKeyOutline: InsettableShape {
    var kind: KPadStyle.KeyShape
    var inset: CGFloat = 0

    func inset(by amount: CGFloat) -> KKeyOutline { KKeyOutline(kind: kind, inset: inset + amount) }

    func path(in bounds: CGRect) -> Path {
        let rect = bounds.insetBy(dx: inset, dy: inset)
        let middle = CGPoint(x: rect.midX, y: rect.midY), radius = min(rect.width, rect.height) / 2
        switch kind {
        case .circle, .none:
            return Path(ellipseIn: rect)
        case .square:
            return Path(roundedRect: rect, cornerRadius: radius * 0.5, style: .continuous)
        case .leaf:
            return UnevenRoundedRectangle(topLeadingRadius: radius * 0.95, bottomLeadingRadius: radius * 0.3, bottomTrailingRadius: radius * 0.95,
                                          topTrailingRadius: radius * 0.3, style: .continuous).path(in: rect)
        case .diamond:
            let side = radius * 1.5
            return Path(roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), cornerRadius: side * 0.2, style: .continuous)
                .applying(CGAffineTransform(translationX: middle.x, y: middle.y).rotated(by: .pi / 4))
        case .hexagon:
            return ring(middle, count: 72) { angle in
                // The distance to a hexagon's edge, eased at the corners.
                let part = (angle + .pi / 6).truncatingRemainder(dividingBy: .pi / 3) - .pi / 6
                return radius * min(0.97, 0.90 / cos(part))
            }
        case .flower:
            return ring(middle, count: 96) { angle in radius * (0.90 + 0.10 * cos(angle * 8)) }
        }
    }

    private func ring(_ middle: CGPoint, count: Int, radius: (CGFloat) -> CGFloat) -> Path {
        var path = Path()
        for i in 0..<count {
            let angle = CGFloat(i) / CGFloat(count) * 2 * .pi
            let r = radius(angle)
            let point = CGPoint(x: middle.x + r * cos(angle), y: middle.y + r * sin(angle))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// How a key moves when pressed.
@available(iOS 26.0, *)
struct KKeyPress: ButtonStyle {
    var style: KPadStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let isDown = configuration.isPressed
        let scale: CGFloat = switch style.press {
        case .shrink: 0.86
        case .pop: 1.18
        case .glow, .spin, .none: 1
        }
        configuration.label
            .scaleEffect(isDown && !reduceMotion ? scale : 1)
            .rotationEffect(.degrees(isDown && style.press == .spin && !reduceMotion ? 40 : 0))
            .overlay {
                KKeyOutline(kind: style.shape)
                    .fill(style.tint.opacity(isDown && (style.press == .glow || reduceMotion) ? 0.45 : 0))
                    .allowsHitTesting(false)
            }
            .animation(.spring(response: 0.22, dampingFraction: 0.55), value: isDown)
    }
}
