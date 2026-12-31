// Modified for Kestrel OS V2 on 2026-12-31.
import SwiftUI

/// Kestrel's own icon artwork, drawn for Kestrel OS by `Scripts/icons/draw.py`.
/// Each app has a full picture and one with a clear background.
@available(iOS 26.0, *)
@MainActor
enum KIconArt {
    private final class Marker {}
    private static var cache: [String: UIImage] = [:]

    static func full(_ app: AppID) -> UIImage? { load("KArt-\(app.rawValue)") }
    static func foreground(_ app: AppID) -> UIImage? { load("KArt-\(app.rawValue)-fg") }

    private static func load(_ name: String) -> UIImage? {
        if let hit = cache[name] { return hit }
        guard let path = Bundle(for: Marker.self).path(forResource: name, ofType: "png"),
              let image = UIImage(contentsOfFile: path) else { return nil }
        cache[name] = image
        return image
    }
}

/// A Kestrel app's icon, in the icon style picked in Settings. The default
/// is Kestrel's own artwork; Dark shows it on a deep version of the app's
/// colors. An icon pack from Kestrel Studio replaces both with its picture.
@available(iOS 26.0, *)
struct AppIcon: View {
    let app: AppID
    let size: CGFloat
    /// Lets Settings preview a style before it is picked.
    var styleOverride: IconStyle? = nil
    var shapeOverride: Int? = nil
    var accentOverride: Int? = nil
    @AppStorage(SettingsKey.iconStyle) var iconStyle = 0
    @AppStorage(SettingsKey.accent) var accent = 0
    @AppStorage(KStudio.shapeKey) private var shapeChoice = 0
    @AppStorage(KStudio.revisionKey) private var studioRevision = 0

    private var style: IconStyle { styleOverride ?? IconStyle(rawValue: iconStyle) ?? .standard }
    private var shape: KIconShape { KIconShape(choice: shapeOverride ?? shapeChoice) }

    /// One flat color per app, between its two palette colors.
    private var flat: Color { app.colors[0].mix(with: app.colors.count > 1 ? app.colors[1] : app.colors[0], by: 0.45) }

    var body: some View {
        Group {
            if styleOverride == nil, let custom = KStudio.iconImage(for: app.rawValue, revision: studioRevision) {
                Image(uiImage: custom)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(shape)
            } else {
                switch style {
                case .standard:
                    if let ink = app.creativeInk {
                        IconArtwork(pair: ink, glyph: app.symbol, initials: "", fraction: 0.54, shine: true, size: size)
                            .clipShape(shape)
                    } else if let art = KIconArt.full(app) {
                        picture(art)
                            .clipShape(shape)
                    } else {
                        flatIcon
                    }
                case .dark:
                    shape
                        .fill(LinearGradient(colors: app.colors.map { $0.mix(with: .black, by: 0.78) }, startPoint: .top, endPoint: .bottom))
                        .overlay {
                            if let art = KIconArt.foreground(app) {
                                picture(art)
                                    .clipShape(shape)
                            } else {
                                glyph.foregroundStyle(flat)
                            }
                        }
                case .flat:
                    flatIcon
                case .clear:
                    glyph
                        .foregroundStyle(.white)
                        .frame(width: size, height: size)
                        .kestrelGlass(shape)
                case .tinted:
                    glyph
                        .foregroundStyle(.white)
                        .frame(width: size, height: size)
                        .kestrelGlass(shape, tint: Theme.accent(accentOverride ?? accent).opacity(0.75))
                case .outline:
                    shape
                        .fill(Color(white: 0.97))
                        .overlay(glyph.foregroundStyle(flat))
                case .mono:
                    shape
                        .fill(Color(white: 0.2))
                        .overlay(glyph.foregroundStyle(Color(white: 0.92)))
                case .classic:
                    shape
                        .fill(LinearGradient(colors: app.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(glyph.foregroundStyle(.white))
                }
            }
        }
        .frame(width: size, height: size)
    }

    /// One solid color with a white glyph, the default look before 4.6.
    private var flatIcon: some View {
        shape
            .fill(flat)
            .overlay(glyph.foregroundStyle(.white))
    }

    private func picture(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: size, height: size)
    }

    private var glyph: some View {
        Image(systemName: app.symbol)
            .font(.system(size: size * 0.42, weight: .medium))
            .symbolRenderingMode(.monochrome)
    }
}

/// Icon shapes from Kestrel Studio.
@available(iOS 26.0, *)
struct KIconShape: Shape {
    let choice: Int

    static let names = ["Rounded", "Circle", "Square", "Soft Square", "Leaf"]

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        switch choice {
        case 1: return Path(ellipseIn: rect)
        case 2: return Path(roundedRect: rect, cornerRadius: side * 0.06)
        case 3: return Path(roundedRect: rect, cornerRadius: side * 0.38, style: .continuous)
        case 4:
            var p = Path()
            let r = side * 0.5
            p.move(to: CGPoint(x: rect.minX, y: rect.minY + r))
            p.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
            p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r), radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.closeSubpath()
            return p
        default: return Path(roundedRect: rect, cornerRadius: side * 0.24, style: .continuous)
        }
    }
}

@available(iOS 26.0, *)
extension View {
    func widgetCard(interactive: Bool = false) -> some View {
        self
            .foregroundStyle(.white)
            .padding(16)
            .kestrelGlass(RoundedRectangle(cornerRadius: 28, style: .continuous), interactive: interactive)
            .environment(\.colorScheme, .dark)
    }
}
