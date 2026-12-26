import SwiftUI

/// A Kestrel app's icon, in the icon style picked in Settings.
@available(iOS 26.0, *)
struct AppIcon: View {
    let app: AppID
    let size: CGFloat
    /// Lets Settings preview a style before it is picked.
    var styleOverride: IconStyle? = nil
    @AppStorage(SettingsKey.iconStyle) var iconStyle = 0
    @AppStorage(SettingsKey.accent) var accent = 0

    private var style: IconStyle { styleOverride ?? IconStyle(rawValue: iconStyle) ?? .standard }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: size * 0.26, style: .continuous) }

    var body: some View {
        Group {
            switch style {
            case .standard:
                shape
                    .fill(LinearGradient(colors: app.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(shape.stroke(.white.opacity(0.18), lineWidth: 1))
                    .overlay(glyph.foregroundStyle(.white))
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
            case .dark:
                shape
                    .fill(LinearGradient(colors: [Color(white: 0.17), Color(white: 0.05)], startPoint: .top, endPoint: .bottom))
                    .overlay(shape.stroke(.white.opacity(0.12), lineWidth: 1))
                    .overlay(glyph.foregroundStyle(LinearGradient(colors: app.colors, startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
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
            }
        }
        .frame(width: size, height: size)
    }

    private var glyph: some View {
        Image(systemName: app.symbol)
            .font(.system(size: size * 0.44, weight: .semibold))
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
