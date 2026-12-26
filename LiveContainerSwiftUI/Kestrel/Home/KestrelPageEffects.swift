import SwiftUI

/// Page-turn effects for the Home Screen, Kestrel's own take on the idea of
/// animated page scrolling. Each icon works out how far its page is from the
/// middle of the screen and moves by that amount, so the whole page appears
/// to turn, spin, fade or fold as you swipe.
enum KPageEffect: Int, CaseIterable, Identifiable {
    case none, cube, fade, shrink, spin, tilt, wave, scatter, flip, zoom, stack

    var id: Int { rawValue }
    static let key = "studio.pageEffect"

    var name: String {
        switch self {
        case .none: return "None"
        case .cube: return "Cube"
        case .fade: return "Fade"
        case .shrink: return "Shrink"
        case .spin: return "Spin"
        case .tilt: return "Tilt"
        case .wave: return "Wave"
        case .scatter: return "Scatter"
        case .flip: return "Flip"
        case .zoom: return "Zoom Out"
        case .stack: return "Card Stack"
        }
    }
}

/// Applied to one Home Screen icon. `inPageX` is the icon's centre across
/// its own page; `index` gives each icon its own lane in some effects.
struct KPageEffectModifier: ViewModifier {
    let effect: KPageEffect
    let pageWidth: Double
    let inPageX: Double
    let inPageY: Double
    let pageHeight: Double
    let index: Int

    func body(content: Content) -> some View {
        if effect == .none || pageWidth <= 0 {
            content
        } else {
            content.visualEffect { [effect, pageWidth, inPageX, inPageY, pageHeight, index] view, proxy in
                let frame = proxy.frame(in: .scrollView(axis: .horizontal))
                // 0 when the icon's page is centred, -1 / 1 one page away.
                let p = max(-1, min(1, (frame.midX - inPageX) / pageWidth))
                let a = abs(p)
                let w = max(frame.width, 1), h = max(frame.height, 1)
                let left = inPageX - w / 2, top = inPageY - h / 2
                // The page's edge and centre, as anchors on this icon.
                let edge = UnitPoint(x: ((p < 0 ? pageWidth : 0) - left) / w, y: (pageHeight / 2 - top) / h)
                let centre = UnitPoint(x: (pageWidth / 2 - left) / w, y: (pageHeight / 2 - top) / h)
                let lane = Double((index * 37) % 11) / 10 - 0.5
                var yAngle = 0.0, xAngle = 0.0, spin = 0.0, scale = 1.0, dx = 0.0, dy = 0.0, alpha = 1.0
                var yAnchor = UnitPoint.center, scaleAnchor = UnitPoint.center
                switch effect {
                case .none: break
                case .cube: yAngle = -p * 80; yAnchor = edge
                case .fade: alpha = 1 - a
                case .shrink: scale = 1 - a * 0.5; scaleAnchor = centre; alpha = 1 - a * 0.6
                case .spin: spin = p * 180; alpha = 1 - a * 0.5
                case .tilt: xAngle = p * 45
                case .wave: dy = sin((inPageX / pageWidth) * .pi * 2 + p * .pi) * a * 120
                case .scatter: dx = lane * a * 300; dy = (lane + 0.3) * a * 500; spin = lane * p * 90
                case .flip: yAngle = p * 180; alpha = a > 0.5 ? 0 : 1
                case .zoom: scale = 1 + a * 0.8; scaleAnchor = centre; alpha = 1 - a
                case .stack:
                    if p < 0 { scale = 1 - a * 0.25; scaleAnchor = centre; dx = a * pageWidth; alpha = 1 - a * 0.7 }
                }
                return view
                    .rotation3DEffect(.degrees(yAngle), axis: (0, 1, 0), anchor: yAnchor, perspective: 0.6)
                    .rotation3DEffect(.degrees(xAngle), axis: (1, 0, 0), anchor: centre, perspective: 0.5)
                    .rotationEffect(.degrees(spin))
                    .scaleEffect(scale, anchor: scaleAnchor)
                    .offset(x: dx, y: dy)
                    .opacity(alpha)
            }
        }
    }
}
