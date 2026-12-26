import SwiftUI

/// A Kestrel app's icon, in the icon style picked in Settings.
/// A Kestrel app's icon, in the icon style picked in Settings. The default
/// is flat: one solid color, a white glyph, no gloss or glow. An icon pack
/// from Kestrel Studio replaces the drawing with the pack's picture.
@available(iOS 26.0, *)
struct AppIcon: View {
    let app: AppID
    let size: CGFloat
    /// Lets Settings preview a style before it is picked.
    var styleOverride: IconStyle? = nil
    @AppStorage(SettingsKey.iconStyle) var iconStyle = 0
    @AppStorage(SettingsKey.accent) var accent = 0
    @AppStorage(KStudio.shapeKey) private var shapeChoice = 0
    @AppStorage(KStudio.revisionKey) private var studioRevision = 0

    private var style: IconStyle { styleOverride ?? IconStyle(rawValue: iconStyle) ?? .standard }
    private var shape: KIconShape { KIconShape(choice: shapeChoice) }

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
                    shape
                        .fill(flat)
                        .overlay(glyph.foregroundStyle(.white))
                case .dark:
                    shape
                        .fill(Color(white: 0.11))
                        .overlay(glyph.foregroundStyle(flat))
                case .clear:
                    glyph
                        .foregroundStyle(.white)
                        .frame(width: size, height: size)
                        .kestrelGlass(shape)
                case .tinted:
                    glyph
                        .foregroundStyle(.white)
                        .frame(width: size, height: size)
                        .kestrelGlass(shape, tint: Theme.accent(accent).opacity(0.75))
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
