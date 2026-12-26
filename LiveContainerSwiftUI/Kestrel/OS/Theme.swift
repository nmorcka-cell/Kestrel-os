//  Modified for Kestrel OS on 2026-12-26 (Kestrel OS items on the Home Screen).
import SwiftUI

@available(iOS 26.0, *)
struct Wallpaper {
    let name: String
    let colors: [Color]
    let glow: Color
}

@available(iOS 26.0, *)
enum Theme {
    static let wallpapers: [Wallpaper] = [
        Wallpaper(name: "Dusk", colors: [Color(red: 0.16, green: 0.12, blue: 0.43), Color(red: 0.08, green: 0.62, blue: 0.70)], glow: Color(red: 1.0, green: 0.62, blue: 0.45)),
        Wallpaper(name: "Ember", colors: [Color(red: 0.35, green: 0.05, blue: 0.20), Color(red: 0.95, green: 0.45, blue: 0.15)], glow: Color(red: 1.0, green: 0.85, blue: 0.40)),
        Wallpaper(name: "Forest", colors: [Color(red: 0.03, green: 0.20, blue: 0.15), Color(red: 0.25, green: 0.60, blue: 0.35)], glow: Color(red: 0.75, green: 1.0, blue: 0.60)),
        Wallpaper(name: "Ocean", colors: [Color(red: 0.02, green: 0.10, blue: 0.30), Color(red: 0.10, green: 0.45, blue: 0.85)], glow: Color(red: 0.40, green: 0.95, blue: 1.0)),
        Wallpaper(name: "Candy", colors: [Color(red: 0.95, green: 0.45, blue: 0.70), Color(red: 0.45, green: 0.40, blue: 0.95)], glow: Color(red: 1.0, green: 0.95, blue: 0.70)),
        Wallpaper(name: "Graphite", colors: [Color(red: 0.08, green: 0.08, blue: 0.10), Color(red: 0.30, green: 0.32, blue: 0.36)], glow: Color(red: 0.60, green: 0.65, blue: 0.75))
    ]

    static let accents: [(name: String, color: Color)] = [
        ("Sky", Color(red: 0.24, green: 0.56, blue: 0.98)),
        ("Violet", Color(red: 0.58, green: 0.38, blue: 0.95)),
        ("Rose", Color(red: 0.95, green: 0.33, blue: 0.52)),
        ("Amber", Color(red: 0.98, green: 0.62, blue: 0.10)),
        ("Mint", Color(red: 0.15, green: 0.75, blue: 0.55)),
        ("Teal", Color(red: 0.10, green: 0.65, blue: 0.75))
    ]

    static func wallpaper(_ index: Int) -> Wallpaper {
        wallpapers[max(0, min(index, wallpapers.count - 1))]
    }

    static func accent(_ index: Int) -> Color {
        accents[max(0, min(index, accents.count - 1))].color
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
    @AppStorage(SettingsKey.parallax) private var parallax = true
    @ObservedObject private var motion = KMotion.shared

    var body: some View {
        if index < 0, let image = KWallpaperPhoto.image {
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
        let wall = Theme.wallpaper(max(index, 0))
        ZStack {
            LinearGradient(colors: wall.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            GeometryReader { geo in
                let size = max(geo.size.width, geo.size.height)
                Circle()
                    .fill(wall.glow.opacity(0.45))
                    .frame(width: size * 0.6, height: size * 0.6)
                    .blur(radius: size * 0.12)
                    .position(x: geo.size.width * 0.75, y: geo.size.height * 0.25)
                Circle()
                    .fill(wall.colors[0].opacity(0.8))
                    .frame(width: size * 0.5, height: size * 0.5)
                    .blur(radius: size * 0.10)
                    .position(x: geo.size.width * 0.15, y: geo.size.height * 0.85)
            }
        }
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
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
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
