// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI

/// How Liquid Glass looks across Kestrel OS. Picked in Settings > Liquid Glass.
@available(iOS 26.0, *)
enum GlassLook: Int, CaseIterable, Identifiable {
    case frosted = 0
    case clear = 1

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .frosted: return "Frosted"
        case .clear: return "Clear"
        }
    }

    var glass: Glass {
        switch self {
        case .frosted: return .regular
        case .clear: return .clear
        }
    }
}

/// Home screen icon looks, in the style of the newest systems.
@available(iOS 26.0, *)
enum IconStyle: Int, CaseIterable, Identifiable {
    case standard = 0
    case dark = 1
    case clear = 2
    case tinted = 3
    case outline = 4
    case mono = 5
    case classic = 6
    case flat = 7

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .standard: return "Default"
        case .dark: return "Dark"
        case .clear: return "Clear"
        case .tinted: return "Tinted"
        case .outline: return "Light"
        case .mono: return "Mono"
        case .classic: return "Gradient"
        case .flat: return "Flat"
        }
    }
}

/// Lock screen clock looks.
@available(iOS 26.0, *)
enum LockClockStyle: Int, CaseIterable, Identifiable {
    case frosted = 0
    case solid = 1

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .frosted: return "Glass"
        case .solid: return "Solid"
        }
    }
}

/// Applies the real Liquid Glass material, in the look chosen in Settings.
@available(iOS 26.0, *)
struct KestrelGlass<S: Shape>: ViewModifier {
    let shape: S
    var tint: Color? = nil
    var interactive: Bool = false
    @AppStorage(SettingsKey.glassLook) var look = 0
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Color(uiColor: .secondarySystemBackground), in: shape)
                .background((tint ?? Color.clear).opacity(0.1), in: shape)
                .overlay(shape.stroke(Color.primary.opacity(0.2), lineWidth: 1))
        } else {
            content.glassEffect(makeGlass(), in: shape)
        }
    }

    private func makeGlass() -> Glass {
        var glass: Glass = contrast == .increased ? .regular : (GlassLook(rawValue: look) ?? .frosted).glass
        if let tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive(true)
        }
        return glass
    }
}

@available(iOS 26.0, *)
extension View {
    /// Liquid Glass behind this view, in Kestrel's chosen look.
    func kestrelGlass<S: Shape>(_ shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(KestrelGlass(shape: shape, tint: tint, interactive: interactive))
    }

    /// Liquid Glass in a capsule, the default shape.
    func kestrelGlass(tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(KestrelGlass(shape: Capsule(), tint: tint, interactive: interactive))
    }
}

/// A round glass button, like the controls in Control Center.
@available(iOS 26.0, *)
struct GlassCircleButton: View {
    let symbol: String
    var size: CGFloat = 60
    var isOn: Bool = false
    var onTint: Color = .accentColor
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .kestrelGlass(Circle(), tint: isOn ? onTint : nil, interactive: true)
    }
}
