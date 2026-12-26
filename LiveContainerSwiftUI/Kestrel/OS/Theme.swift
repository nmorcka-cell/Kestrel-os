//  Modified for Kestrel OS on 2026-12-26 (Kestrel OS items on the Home Screen).
import SwiftUI

@available(iOS 26.0, *)
struct Wallpaper {
    let name: String
    let colors: [Color]
    let glow: Color
    var style: WallStyle = .glow
}

/// How a wallpaper draws its colors. All Kestrel originals.
enum WallStyle: Int, CaseIterable {
    case glow, mesh, rings, waves, aurora, dots, stripes, horizon
    // Kestrel OS 5.0
    case rays, bubbles, grid, peaks

    var name: String {
        switch self {
        case .glow: return "Glow"
        case .mesh: return "Mesh"
        case .rings: return "Rings"
        case .waves: return "Waves"
        case .aurora: return "Aurora"
        case .dots: return "Dots"
        case .stripes: return "Stripes"
        case .horizon: return "Horizon"
        case .rays: return "Rays"
        case .bubbles: return "Bubbles"
        case .grid: return "Grid"
        case .peaks: return "Peaks"
        }
    }
}

@available(iOS 26.0, *)
enum Theme {
    static let wallpapers: [Wallpaper] = [
        Wallpaper(name: "Dusk", colors: [Color(red: 0.16, green: 0.12, blue: 0.43), Color(red: 0.08, green: 0.62, blue: 0.70)], glow: Color(red: 1.0, green: 0.62, blue: 0.45)),
        Wallpaper(name: "Ember", colors: [Color(red: 0.35, green: 0.05, blue: 0.20), Color(red: 0.95, green: 0.45, blue: 0.15)], glow: Color(red: 1.0, green: 0.85, blue: 0.40)),
        Wallpaper(name: "Forest", colors: [Color(red: 0.03, green: 0.20, blue: 0.15), Color(red: 0.25, green: 0.60, blue: 0.35)], glow: Color(red: 0.75, green: 1.0, blue: 0.60)),
        Wallpaper(name: "Ocean", colors: [Color(red: 0.02, green: 0.10, blue: 0.30), Color(red: 0.10, green: 0.45, blue: 0.85)], glow: Color(red: 0.40, green: 0.95, blue: 1.0)),
        Wallpaper(name: "Candy", colors: [Color(red: 0.95, green: 0.45, blue: 0.70), Color(red: 0.45, green: 0.40, blue: 0.95)], glow: Color(red: 1.0, green: 0.95, blue: 0.70)),
        Wallpaper(name: "Graphite", colors: [Color(red: 0.08, green: 0.08, blue: 0.10), Color(red: 0.30, green: 0.32, blue: 0.36)], glow: Color(red: 0.60, green: 0.65, blue: 0.75)),
        Wallpaper(name: "Lagoon", colors: [rgb(0.02, 0.35, 0.45), rgb(0.10, 0.75, 0.70)], glow: rgb(0.85, 1.0, 0.90), style: .mesh),
        Wallpaper(name: "Sunset Mesh", colors: [rgb(0.95, 0.35, 0.30), rgb(0.40, 0.10, 0.45)], glow: rgb(1.0, 0.80, 0.40), style: .mesh),
        Wallpaper(name: "Grape Mesh", colors: [rgb(0.30, 0.10, 0.55), rgb(0.85, 0.30, 0.65)], glow: rgb(0.55, 0.70, 1.0), style: .mesh),
        Wallpaper(name: "Mint Mesh", colors: [rgb(0.70, 0.95, 0.85), rgb(0.20, 0.55, 0.60)], glow: rgb(1.0, 1.0, 0.85), style: .mesh),
        Wallpaper(name: "Orbit", colors: [rgb(0.05, 0.06, 0.18), rgb(0.20, 0.25, 0.60)], glow: rgb(0.55, 0.75, 1.0), style: .rings),
        Wallpaper(name: "Coral Rings", colors: [rgb(0.98, 0.55, 0.45), rgb(0.85, 0.25, 0.40)], glow: rgb(1.0, 0.90, 0.75), style: .rings),
        Wallpaper(name: "Tide", colors: [rgb(0.03, 0.18, 0.40), rgb(0.15, 0.55, 0.85)], glow: rgb(0.70, 0.95, 1.0), style: .waves),
        Wallpaper(name: "Dune", colors: [rgb(0.90, 0.70, 0.45), rgb(0.70, 0.40, 0.25)], glow: rgb(1.0, 0.92, 0.75), style: .waves),
        Wallpaper(name: "Moss Waves", colors: [rgb(0.10, 0.30, 0.18), rgb(0.45, 0.65, 0.30)], glow: rgb(0.85, 1.0, 0.70), style: .waves),
        Wallpaper(name: "Northern", colors: [rgb(0.02, 0.04, 0.12), rgb(0.05, 0.15, 0.25)], glow: rgb(0.30, 1.0, 0.65), style: .aurora),
        Wallpaper(name: "Pink Sky", colors: [rgb(0.08, 0.04, 0.15), rgb(0.20, 0.08, 0.30)], glow: rgb(1.0, 0.40, 0.75), style: .aurora),
        Wallpaper(name: "Night Dots", colors: [rgb(0.06, 0.07, 0.12), rgb(0.16, 0.18, 0.28)], glow: rgb(0.95, 0.85, 0.55), style: .dots),
        Wallpaper(name: "Paper", colors: [rgb(0.96, 0.94, 0.90), rgb(0.86, 0.84, 0.80)], glow: rgb(0.55, 0.50, 0.45), style: .dots),
        Wallpaper(name: "Bands", colors: [rgb(0.20, 0.30, 0.85), rgb(0.95, 0.45, 0.55)], glow: rgb(1.0, 0.85, 0.40), style: .stripes),
        Wallpaper(name: "Citrus", colors: [rgb(1.0, 0.80, 0.25), rgb(0.95, 0.45, 0.15)], glow: rgb(0.35, 0.75, 0.35), style: .stripes),
        Wallpaper(name: "Daybreak", colors: [rgb(0.25, 0.45, 0.85), rgb(1.0, 0.75, 0.55)], glow: rgb(1.0, 0.95, 0.80), style: .horizon),
        Wallpaper(name: "Nightfall", colors: [rgb(0.05, 0.05, 0.20), rgb(0.55, 0.20, 0.40)], glow: rgb(1.0, 0.60, 0.40), style: .horizon),
        Wallpaper(name: "Ice", colors: [rgb(0.85, 0.93, 1.0), rgb(0.55, 0.70, 0.90)], glow: rgb(1.0, 1.0, 1.0), style: .glow),
        Wallpaper(name: "Ink", colors: [rgb(0.0, 0.0, 0.0), rgb(0.07, 0.07, 0.09)], glow: rgb(0.25, 0.30, 0.45), style: .glow),
        Wallpaper(name: "Lavender", colors: [rgb(0.80, 0.75, 0.98), rgb(0.55, 0.45, 0.85)], glow: rgb(1.0, 0.90, 0.95), style: .mesh),
        Wallpaper(name: "Volcano", colors: [rgb(0.10, 0.02, 0.02), rgb(0.60, 0.08, 0.05)], glow: rgb(1.0, 0.55, 0.10), style: .aurora),
        Wallpaper(name: "Pool", colors: [rgb(0.55, 0.90, 0.98), rgb(0.10, 0.55, 0.85)], glow: rgb(1.0, 1.0, 1.0), style: .waves),
        Wallpaper(name: "Retro", colors: [rgb(0.15, 0.05, 0.30), rgb(0.95, 0.35, 0.55)], glow: rgb(1.0, 0.85, 0.30), style: .horizon),
        Wallpaper(name: "Sunburst", colors: [rgb(0.96, 0.52, 0.20), rgb(0.80, 0.16, 0.30)], glow: rgb(1.0, 0.88, 0.50), style: .rays),
        Wallpaper(name: "Spotlight", colors: [rgb(0.10, 0.08, 0.28), rgb(0.02, 0.02, 0.08)], glow: rgb(0.55, 0.60, 1.0), style: .rays),
        Wallpaper(name: "Fizz", colors: [rgb(0.12, 0.62, 0.78), rgb(0.06, 0.28, 0.58)], glow: rgb(0.90, 1.0, 1.0), style: .bubbles),
        Wallpaper(name: "Lava Lamp", colors: [rgb(0.42, 0.06, 0.30), rgb(0.90, 0.26, 0.22)], glow: rgb(1.0, 0.72, 0.30), style: .bubbles),
        Wallpaper(name: "Night Grid", colors: [rgb(0.05, 0.03, 0.16), rgb(0.36, 0.08, 0.42)], glow: rgb(1.0, 0.36, 0.80), style: .grid),
        Wallpaper(name: "Blueprint", colors: [rgb(0.06, 0.22, 0.48), rgb(0.08, 0.34, 0.66)], glow: rgb(0.80, 0.92, 1.0), style: .grid),
        Wallpaper(name: "First Light", colors: [rgb(0.98, 0.70, 0.56), rgb(0.30, 0.26, 0.52)], glow: rgb(1.0, 0.94, 0.78), style: .peaks),
        Wallpaper(name: "Pine Ridge", colors: [rgb(0.62, 0.80, 0.86), rgb(0.06, 0.24, 0.26)], glow: rgb(1.0, 1.0, 0.92), style: .peaks)
    ]

    static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

    /// The wallpaper made in the custom maker (index -2).
    static var custom: Wallpaper {
        let d = UserDefaults.standard
        func color(_ key: String, _ fallback: [Double]) -> Color {
            let v = (d.array(forKey: key) as? [Double]) ?? fallback
            return v.count == 3 ? rgb(v[0], v[1], v[2]) : rgb(fallback[0], fallback[1], fallback[2])
        }
        return Wallpaper(name: "Custom",
                         colors: [color("os.customWall.a", [0.15, 0.20, 0.55]), color("os.customWall.b", [0.90, 0.40, 0.55])],
                         glow: color("os.customWall.c", [1.0, 0.85, 0.50]),
                         style: WallStyle(rawValue: d.integer(forKey: "os.customWall.style")) ?? .mesh)
    }

    static let accents: [(name: String, color: Color)] = [
        ("Sky", Color(red: 0.24, green: 0.56, blue: 0.98)),
        ("Violet", Color(red: 0.58, green: 0.38, blue: 0.95)),
        ("Rose", Color(red: 0.95, green: 0.33, blue: 0.52)),
        ("Amber", Color(red: 0.98, green: 0.62, blue: 0.10)),
        ("Mint", Color(red: 0.15, green: 0.75, blue: 0.55)),
        ("Teal", Color(red: 0.10, green: 0.65, blue: 0.75))
    ]

    static func wallpaper(_ index: Int) -> Wallpaper {
        if index == -2 { return custom }
        if index == KTheme.themeWallpaper { return KTheme.wallpaperTheme?.wallpaper ?? wallpapers[0] }
        return wallpapers[max(0, min(index, wallpapers.count - 1))]
    }

    /// -1 is a color of your own, from Settings > Colors.
    static func accent(_ index: Int) -> Color {
        if index == KPaletteStore.customAccent { return KPaletteStore.shared.palette.accent.color }
        return accents[max(0, min(index, accents.count - 1))].color
    }

    static func colorScheme(_ appearance: Int) -> ColorScheme? {
        switch appearance {
        case 1: return .light
        case 2: return .dark
        default: return nil
        }
    }
}

/// The wallpaper: one of the gradients, or a photo (index -1), which moves
/// a little with the device when Parallax is on.
@available(iOS 26.0, *)
struct WallpaperView: View {
    let index: Int
    /// Whether it may move, where the Animated Wallpaper setting is on.
    var allowsMotion = false
    var isPaused = false
    @AppStorage(SettingsKey.parallax) private var parallax = true
    @AppStorage(KTheme.animatedKey) private var isAnimated = false
    @AppStorage(KTheme.speedKey) private var speed = 1.0
    @ObservedObject private var motion = KMotion.shared

    var body: some View {
        if index == -1, let image = KWallpaperPhoto.image {
            GeometryReader { geo in
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width + 40, height: geo.size.height + 40)
                    .offset(x: parallax ? motion.x * 20 - 20 : -20, y: parallax ? motion.y * 20 - 20 : -20)
                    .clipped()
            }
            .onAppear { if parallax { motion.start() } }
        } else {
            gradient
        }
    }

    @ViewBuilder private var gradient: some View {
        let wall = Theme.wallpaper(index < -1 ? index : max(index, 0))
        if allowsMotion && isAnimated {
            KLiveWallpaper(wall: wall, speed: speed, isPaused: isPaused)
        } else {
            KWallpaperArt(wall: wall)
        }
    }
}

/// Draws a wallpaper in its style.
@available(iOS 26.0, *)
struct KWallpaperArt: View {
    let wall: Wallpaper
    /// Seconds into the animation; 0 is the still picture.
    var time = 0.0

    /// A slow swing between -1 and 1, still at 0 when time is 0.
    private func swing(_ period: Double, _ offset: Double = 0) -> Double {
        time == 0 ? 0 : sin(time * 2 * .pi / period + offset)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let size = max(w, h)
            let a = wall.colors[0], b = wall.colors.count > 1 ? wall.colors[1] : wall.colors[0], c = wall.glow
            ZStack {
                switch wall.style {
                case .glow:
                    LinearGradient(colors: [a, b], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Circle().fill(c.opacity(0.45)).frame(width: size * 0.6, height: size * 0.6).blur(radius: size * 0.12).position(x: w * (0.75 + 0.14 * swing(19)), y: h * (0.25 + 0.12 * swing(23, 1)))
                    Circle().fill(a.opacity(0.8)).frame(width: size * 0.5, height: size * 0.5).blur(radius: size * 0.10).position(x: w * (0.15 + 0.12 * swing(27, 2)), y: h * (0.85 + 0.08 * swing(17)))
                case .mesh:
                    MeshGradient(width: 3, height: 3, points: [
                        [0, 0], [Float(0.5 + 0.18 * swing(16)), 0], [1, 0],
                        [0, Float(0.5 + 0.16 * swing(21, 1))], [Float(0.62 + 0.2 * swing(18, 2)), Float(0.42 + 0.18 * swing(24))], [1, Float(0.5 + 0.16 * swing(19, 3))],
                        [0, 1], [Float(0.5 + 0.18 * swing(22, 4)), 1], [1, 1]
                    ], colors: [a, c, b, b, a, c, c, b, a])
                case .rings:
                    RadialGradient(colors: [b, a], center: .center, startRadius: 0, endRadius: size * 0.7)
                    ForEach(0..<7, id: \.self) { i in
                        Circle()
                            .stroke(c.opacity(0.10 + Double(i) * 0.03 + 0.06 * swing(8, -Double(i) * 0.8)), lineWidth: size * 0.012)
                            .frame(width: size * (0.2 + Double(i) * 0.16), height: size * (0.2 + Double(i) * 0.16))
                            .scaleEffect(1 + 0.03 * swing(8, -Double(i) * 0.8))
                            .position(x: w * 0.5, y: h * 0.42)
                    }
                case .waves:
                    LinearGradient(colors: [a, b], startPoint: .top, endPoint: .bottom)
                    ForEach(0..<5, id: \.self) { i in
                        KWave(phase: Double(i) * 0.9 + time * (0.16 + Double(i) * 0.05) * (i % 2 == 0 ? 1 : -1), amplitude: 0.05 + Double(i) * 0.01)
                            .fill(c.opacity(0.10 + Double(i) * 0.05))
                            .offset(y: h * (0.25 + Double(i) * 0.12))
                    }
                case .aurora:
                    LinearGradient(colors: [a, b], startPoint: .top, endPoint: .bottom)
                    Ellipse().fill(c.opacity(0.55)).frame(width: w * 1.3, height: h * 0.25).rotationEffect(.degrees(-18 + 9 * swing(26))).blur(radius: size * 0.08).position(x: w * (0.5 + 0.12 * swing(21)), y: h * (0.30 + 0.05 * swing(15, 1)))
                    Ellipse().fill(c.opacity(0.35)).frame(width: w * 1.1, height: h * 0.18).rotationEffect(.degrees(12 + 10 * swing(19, 2))).blur(radius: size * 0.07).position(x: w * (0.6 + 0.14 * swing(24, 3)), y: h * (0.45 + 0.06 * swing(17)))
                    Ellipse().fill(b.opacity(0.6)).frame(width: w * 0.9, height: h * 0.2).blur(radius: size * 0.06).position(x: w * (0.3 + 0.1 * swing(29, 1)), y: h * 0.62)
                case .dots:
                    LinearGradient(colors: [a, b], startPoint: UnitPoint(x: 0.15 * swing(18), y: 0), endPoint: UnitPoint(x: 1, y: 1 + 0.15 * swing(22)))
                    Canvas { ctx, canvas in
                        let step = max(canvas.width, canvas.height) / 28
                        var y = step / 2
                        var row = 0
                        while y < canvas.height {
                            var x = row % 2 == 0 ? step / 2 : step
                            while x < canvas.width {
                                let r = step * 0.12
                                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(c.opacity(0.35)))
                                x += step
                            }
                            y += step
                            row += 1
                        }
                    }
                case .stripes:
                    LinearGradient(colors: [a, b], startPoint: .leading, endPoint: .trailing)
                    HStack(spacing: 0) {
                        ForEach(0..<6, id: \.self) { i in
                            Rectangle().fill(i % 2 == 0 ? c.opacity(0.18) : Color.clear)
                        }
                    }
                    .rotationEffect(.degrees(-28))
                    .scaleEffect(2)
                    .offset(x: w * 0.12 * swing(30))
                case .horizon:
                    LinearGradient(colors: [a, b], startPoint: .top, endPoint: .bottom)
                    Circle().fill(LinearGradient(colors: [c, b], startPoint: .top, endPoint: .bottom))
                        .frame(width: size * 0.45, height: size * 0.45)
                        .position(x: w * 0.5, y: h * (0.62 + 0.035 * swing(20)))
                    Rectangle().fill(LinearGradient(colors: [a.opacity(0.9), a], startPoint: .top, endPoint: .bottom))
                        .frame(height: h * 0.32)
                        .position(x: w * 0.5, y: h * 0.84)
                case .rays:
                    LinearGradient(colors: [a, b], startPoint: .top, endPoint: .bottom)
                    Canvas { drawing, canvas in
                        let from = CGPoint(x: canvas.width * 0.5, y: canvas.height * 0.9)
                        let far = hypot(canvas.width, canvas.height)
                        for i in 0..<14 {
                            let angle = Double(i) / 14 * 2 * .pi + time * 0.03
                            var ray = Path()
                            ray.move(to: from)
                            ray.addLine(to: CGPoint(x: from.x + cos(angle) * far, y: from.y + sin(angle) * far))
                            ray.addLine(to: CGPoint(x: from.x + cos(angle + .pi / 14) * far, y: from.y + sin(angle + .pi / 14) * far))
                            ray.closeSubpath()
                            drawing.fill(ray, with: .radialGradient(Gradient(colors: [c.opacity(0.42), c.opacity(0.04)]), center: from, startRadius: 0, endRadius: far * 0.8))
                        }
                    }
                case .bubbles:
                    LinearGradient(colors: [a, b], startPoint: .top, endPoint: .bottom)
                    ForEach(0..<16, id: \.self) { i in
                        let part = Double((i * 7 + 3) % 16) / 16, wide = size * (0.05 + Double((i * 5) % 7) * 0.028)
                        Circle()
                            .fill(RadialGradient(colors: [c.opacity(0.05), c.opacity(0.32)], center: .init(x: 0.4, y: 0.35), startRadius: 0, endRadius: wide * 0.6))
                            .frame(width: wide, height: wide)
                            .position(x: w * (0.04 + part * 0.92 + 0.02 * swing(9 + Double(i), Double(i))), y: h * (Double((i * 11 + 5) % 16) / 15 + 0.05 * swing(14 + Double(i % 5) * 3, Double(i))))
                    }
                case .grid:
                    LinearGradient(colors: [a, b], startPoint: .top, endPoint: .bottom)
                    Canvas { drawing, canvas in
                        let top = canvas.height * 0.52, deep = canvas.height - top
                        var lines = Path()
                        for i in -14...14 {
                            lines.move(to: CGPoint(x: canvas.width / 2 + Double(i) * canvas.width * 0.03, y: top))
                            lines.addLine(to: CGPoint(x: canvas.width / 2 + Double(i) * canvas.width * 0.26, y: canvas.height))
                        }
                        let slide = (time * 0.25).truncatingRemainder(dividingBy: 1)
                        for i in 0..<12 {
                            let part = (Double(i) + slide) / 12
                            lines.move(to: CGPoint(x: 0, y: top + deep * part * part))
                            lines.addLine(to: CGPoint(x: canvas.width, y: top + deep * part * part))
                        }
                        drawing.stroke(lines, with: .linearGradient(Gradient(colors: [c.opacity(0), c.opacity(0.6)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: canvas.height)), lineWidth: 1.5)
                    }
                    Circle().fill(LinearGradient(colors: [c, c.opacity(0.1)], startPoint: .top, endPoint: .bottom))
                        .frame(width: size * 0.22, height: size * 0.22)
                        .position(x: w * 0.5, y: h * 0.40)
                case .peaks:
                    LinearGradient(colors: [a, c], startPoint: .top, endPoint: .center)
                    Circle().fill(c).frame(width: size * 0.13, height: size * 0.13).position(x: w * 0.68, y: h * (0.30 + 0.02 * swing(24)))
                    ForEach(0..<4, id: \.self) { i in
                        KPeaks(seed: i, height: 0.30 - Double(i) * 0.03)
                            .fill(b.opacity(0.35 + Double(i) * 0.21))
                            .offset(x: w * 0.012 * swing(30, Double(i)), y: h * (0.32 + Double(i) * 0.14))
                    }
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }
}

/// A row of mountains, for the Peaks style.
@available(iOS 26.0, *)
struct KPeaks: Shape {
    let seed: Int
    let height: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = 9
        path.move(to: CGPoint(x: -rect.width * 0.05, y: rect.height))
        for i in 0...count {
            // High and low points take turns, each a little different.
            let tall = Double((i * 7 + seed * 5) % 10) / 10
            let y = i % 2 == 0 ? height * (0.75 + tall * 0.25) : height * tall * 0.45
            path.addLine(to: CGPoint(x: rect.width * (Double(i) / Double(count) * 1.1 - 0.05), y: rect.height * y))
        }
        path.addLine(to: CGPoint(x: rect.width * 1.05, y: rect.height))
        path.closeSubpath()
        return path
    }
}

/// A soft wave across the full width, for the Waves style.
@available(iOS 26.0, *)
struct KWave: Shape {
    var phase: Double
    var amplitude: Double

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: rect.height * 0.1))
        let steps = 60
        for i in 0...steps {
            let x = rect.width * Double(i) / Double(steps)
            let y = rect.height * (0.1 + amplitude * sin(Double(i) / Double(steps) * .pi * 2 + phase))
            p.addLine(to: CGPoint(x: x, y: y))
        }
        p.addLine(to: CGPoint(x: rect.width, y: rect.height))
        p.addLine(to: CGPoint(x: 0, y: rect.height))
        p.closeSubpath()
        return p
    }
}

@available(iOS 26.0, *)
enum TimeText {
    static func time(_ date: Date, use24h: Bool, seconds: Bool = false, zone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.timeZone = zone
        if use24h {
            f.dateFormat = seconds ? "HH:mm:ss" : "HH:mm"
        } else {
            f.dateFormat = seconds ? "h:mm:ss" : "h:mm"
        }
        return f.string(from: date)
    }

    static func ampm(_ date: Date, zone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.timeZone = zone
        f.dateFormat = "a"
        return f.string(from: date)
    }

    static func duration(_ interval: TimeInterval, hundredths: Bool) -> String {
        let total = max(0, interval)
        let minutes = Int(total) / 60
        let secs = Int(total) % 60
        if hundredths {
            let hs = Int((total - floor(total)) * 100)
            return String(format: "%02d:%02d.%02d", minutes, secs, hs)
        }
        let hours = minutes / 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes % 60, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }
}

@available(iOS 26.0, *)
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.snappy(duration: 0.22), value: configuration.isPressed)
    }
}

@available(iOS 26.0, *)
enum Direction {
    case up, down, left, right

    var opposite: Direction {
        switch self {
        case .up: return .down
        case .down: return .up
        case .left: return .right
        case .right: return .left
        }
    }

    /// Turns a swipe into a direction, or nil if it was too short.
    static func from(translation: CGSize, minimum: CGFloat = 20) -> Direction? {
        let dx = translation.width
        let dy = translation.height
        guard max(abs(dx), abs(dy)) >= minimum else { return nil }
        if abs(dx) > abs(dy) {
            return dx > 0 ? .right : .left
        }
        return dy > 0 ? .down : .up
    }
}
