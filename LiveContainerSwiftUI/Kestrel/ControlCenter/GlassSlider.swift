import SwiftUI

/// A tall glass slider, like brightness and volume.
@available(iOS 26.0, *)
struct GlassSlider: View {
    @Binding var value: Double
    let symbol: String
    var minimum: Double = 0
    var title = ""

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height
            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(.white.opacity(0.9))
                    .frame(height: height * value)
                Image(systemName: symbol)
                    .font(.title3)
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(value > 0.2 ? Color.black.opacity(0.7) : Color.white)
                    .padding(.bottom, 16)
            }
            .frame(width: geo.size.width, height: height, alignment: .bottom)
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let fraction = 1 - drag.location.y / max(height, 1)
                        value = min(1, max(minimum, fraction))
                    }
            )
        }
        .kestrelGlass(RoundedRectangle(cornerRadius: 30, style: .continuous), interactive: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value.formatted(.percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(1, value + 0.1)
            case .decrement: value = max(minimum, value - 0.1)
            @unknown default: break
            }
        }
    }
}
