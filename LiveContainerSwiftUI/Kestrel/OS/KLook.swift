import SwiftUI

// Pieces every Kestrel app shares, so they look like one system: cards for
// content, colored tiles for symbols, and headers. Glass stays on what floats
// above content, like bars and players.

@available(iOS 26.0, *)
private struct KCardStyle: ViewModifier {
    let radius: Double
    let padding: Double?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @ObservedObject private var colors = KPaletteStore.shared

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .padding(padding ?? 0)
            .background {
                let usual = scheme == .dark ? (contrast == .increased ? 0.16 : 0.09) : (contrast == .increased ? 1 : 0.78)
                let palette = colors.palette
                shape.fill(Color.white.mix(with: palette.accent.color, by: palette.cardTint * (scheme == .dark ? 0.8 : 0.35))
                    .opacity(min(1, usual * (contrast == .increased ? 1 : palette.cardOpacity) + (scheme == .dark ? palette.cardTint * 0.12 : 0))))
            }
            .overlay {
                shape.strokeBorder(Color.primary.opacity(contrast == .increased ? 0.35 : 0.07), lineWidth: contrast == .increased ? 1 : 0.5)
            }
            .contentShape(shape)
    }
}

@available(iOS 26.0, *)
extension View {
    /// A card that holds content.
    func kCard(radius: Double = 26, padding: Double? = 18) -> some View {
        modifier(KCardStyle(radius: radius, padding: padding))
    }
}

/// A white symbol on a rounded, softly lit color.
@available(iOS 26.0, *)
struct KSymbolTile: View {
    let symbol: String
    let color: Color
    @ScaledMetric private var size: Double

    init(symbol: String, color: Color, size: Double = 30) {
        self.symbol = symbol
        self.color = color
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
        Image(systemName: symbol)
            .font(.system(size: size * 0.47, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(LinearGradient(colors: [color.mix(with: .white, by: 0.16), color.mix(with: .black, by: 0.12)], startPoint: .top, endPoint: .bottom), in: shape)
            .overlay { shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.4), .clear], startPoint: .top, endPoint: .bottom), lineWidth: 0.75) }
            .accessibilityHidden(true)
    }
}

/// The top of a Settings page: its symbol, its name and what it is for.
@available(iOS 26.0, *)
struct KPageHeader: View {
    let title: String
    let text: String
    let symbol: String
    let color: Color

    var body: some View {
        VStack(spacing: 10) {
            KSymbolTile(symbol: symbol, color: color, size: 64)
            Text(title).font(.title2.bold())
            Text(text).font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: 420)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A big round button with words in it, like a stopwatch's.
@available(iOS 26.0, *)
struct KRoundTextButton: View {
    let title: String
    let color: Color
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .foregroundStyle(color)
                .frame(width: 88, height: 88)
                .background(color.opacity(0.2), in: .circle)
                .overlay { Circle().inset(by: 4).strokeBorder(color.opacity(0.35), lineWidth: 1.5) }
                .contentShape(.circle)
        }
        .buttonStyle(KCardPress())
        .opacity(isEnabled ? 1 : 0.4)
    }
}

/// Cards and big buttons sink a little when pressed.
@available(iOS 26.0, *)
struct KCardPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

/// The soft color behind each app, drawn once for the whole window.
@available(iOS 26.0, *)
struct KBackdropArt: View {
    let app: AppID
    @ObservedObject private var colors = KPaletteStore.shared
    @Environment(\.colorScheme) private var scheme

    private var pair: (Color, Color) {
        let palette = colors.palette
        if palette.mode == .single || palette.apps[app.rawValue] != nil { return palette.colors(for: app) }
        return usual
    }

    private var usual: (Color, Color) {
        switch app {
        // Their own near-black colors make a dull gray in light mode.
        case .clock where scheme == .light, .calculator where scheme == .light, .camera where scheme == .light: (.orange, Color(red: 0.55, green: 0.62, blue: 0.85))
        default: (app.colors[0], app.colors.count > 1 ? app.colors[1] : app.colors[0])
        }
    }

    var body: some View {
        let dark = scheme == .dark
        let base = dark ? Color(white: 0.07) : Color(white: 0.95)
        let (first, second) = pair
        // Never so strong that text on it gets hard to read.
        let amount = colors.palette.strength
        let strong = base.mix(with: first, by: min(0.68, (dark ? 0.42 : 0.34) * amount))
        let soft = base.mix(with: second, by: min(0.6, (dark ? 0.30 : 0.18) * amount))
        let faint = base.mix(with: first, by: min(0.4, (dark ? 0.12 : 0.08) * amount))
        Group {
            switch colors.palette.backdrop {
            case .mesh: mesh(strong, soft, faint, base)
            case .gradient: LinearGradient(colors: [strong, soft], startPoint: .topLeading, endPoint: .bottomTrailing)
            case .solid: strong
            case .off: Color(.systemGroupedBackground)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func mesh(_ strong: Color, _ soft: Color, _ faint: Color, _ base: Color) -> some View {
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.55, 0], [1, 0],
            [0, 0.45], [0.5, 0.35], [1, 0.5],
            [0, 1], [0.5, 1], [1, 1]
        ], colors: [strong, soft, strong, soft, faint, faint, faint, base, soft])
    }
}
