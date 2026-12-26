import SwiftUI

/// Where each window goes in Exposé: a grid that always fits the screen.
enum KExposeLayout {
    static func slots(count: Int, in area: CGRect) -> [CGRect] {
        guard count > 0, area.width > 0, area.height > 0 else { return [] }
        let gap = min(28, area.width * 0.04)
        // The column count whose cells come closest to the screen's own shape.
        let shape = area.width / area.height
        let columns = (1...count).min { first, second in
            waste(first, count, area, shape) < waste(second, count, area, shape)
        } ?? 1
        let rows = Int((Double(count) / Double(columns)).rounded(.up))
        let width = (area.width - gap * Double(columns + 1)) / Double(columns)
        let height = (area.height - gap * Double(rows + 1)) / Double(rows)
        return (0..<count).map { index in
            let row = index / columns, column = index % columns
            // A short last row sits in the middle.
            let inRow = row == rows - 1 ? count - row * columns : columns
            let rowWidth = Double(inRow) * width + Double(inRow - 1) * gap
            let x = area.midX - rowWidth / 2 + Double(column) * (width + gap)
            let y = area.minY + gap + Double(row) * (height + gap)
            return CGRect(x: x, y: y, width: width, height: height)
        }
    }

    private static func waste(_ columns: Int, _ count: Int, _ area: CGRect, _ shape: Double) -> Double {
        let rows = (Double(count) / Double(columns)).rounded(.up)
        let cell = (area.width / Double(columns)) / (area.height / rows)
        let empty = rows * Double(columns) - Double(count)
        return abs(log(cell / shape)) + empty * 0.12
    }
}

/// The card being dragged in Exposé. On its own, so a drag redraws that
/// window alone and not everything that watches OSState.
@available(iOS 26.0, *)
@MainActor
final class KExposeDrag: ObservableObject {
    static let shared = KExposeDrag()
    @Published var window: UUID?
    @Published var offset = 0.0
}

/// Moves a real window into its place in Exposé, and back.
@available(iOS 26.0, *)
struct KExposePlacement: ViewModifier {
    let window: KWindow
    let frame: CGRect
    let slot: CGRect?
    let layer: CGSize
    /// Floating windows have their own corners and shadow; full-screen ones
    /// get them only here.
    let isFloating: Bool

    @ObservedObject private var drag = KExposeDrag.shared

    func body(content: Content) -> some View {
        let isOn = slot != nil
        let slot = slot ?? frame
        let scale = isOn ? min(slot.width / max(frame.width, 1), slot.height / max(frame.height, 1), 1) : 1
        let pulled = isOn && drag.window == window.id ? drag.offset : 0
        let hidden = window.minimized && !isOn
        content
            // Left outside the window's edge when floating, so its shadow stays.
            .clipShape(RoundedRectangle(cornerRadius: isOn && !isFloating ? 24 / max(scale, 0.1) : 0, style: .continuous)
                .inset(by: isFloating ? -90 : 0))
            .shadow(color: .black.opacity(isOn && !isFloating ? 0.35 : 0), radius: 24 / max(scale, 0.1), y: 12)
            .position(x: frame.midX, y: frame.midY)
            .scaleEffect(hidden ? 0.2 : scale,
                         anchor: hidden ? .bottom : UnitPoint(x: frame.midX / max(layer.width, 1), y: frame.midY / max(layer.height, 1)))
            .offset(x: slot.midX - frame.midX, y: slot.midY - frame.midY + pulled)
            .opacity(hidden ? 0 : 1 - min(0.7, abs(pulled) / 500))
    }
}

/// Exposé's controls, over the real windows: a target on each one to pick or
/// throw it away, its name, and the buttons at the bottom.
@available(iOS 26.0, *)
struct KExposeView: View {
    @EnvironmentObject private var os: OSState
    @ObservedObject private var drag = KExposeDrag.shared
    @State private var appeared = false

    var body: some View {
        let windows = os.exposeWindows
        let slots = KExposeLayout.slots(count: windows.count, in: os.exposeArea)
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { os.toggleExpose() }
                .accessibilityLabel("Close Exposé")
                .accessibilityAddTraits(.isButton)

            ForEach(Array(zip(windows, slots)), id: \.0.id) { window, slot in
                card(window, slot: slot)
            }

            if windows.isEmpty {
                ContentUnavailableView("No Open Windows", systemImage: "rectangle.3.group", description: Text("Apps you open show here."))
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .bottom) { controls(windows) }
        .opacity(appeared ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.25).delay(0.12)) { appeared = true } }
        .onDisappear { drag.window = nil }
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
    }

    private func card(_ window: KWindow, slot: CGRect) -> some View {
        let frame = os.frame(of: window)
        let scale = min(slot.width / max(frame.width, 1), slot.height / max(frame.height, 1), 1)
        let size = CGSize(width: frame.width * scale, height: frame.height * scale)
        let pulled = drag.window == window.id ? drag.offset : 0
        return Color.clear
            .contentShape(.rect(cornerRadius: 24))
            .onTapGesture { pick(window) }
            .gesture(throwAway(window))
            .overlay(alignment: .topLeading) {
                Button { close(window) } label: {
                    Label("Close \(window.app.name)", systemImage: "xmark")
                        .labelStyle(.iconOnly)
                        .font(.footnote.bold())
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle().inset(by: -8))
                }
                .buttonStyle(.plain)
                .kestrelGlass(Circle(), interactive: true)
                .offset(x: -10, y: -10)
            }
            .overlay(alignment: .bottom) {
                Label {
                    Text(window.app.name).lineLimit(1)
                } icon: {
                    AppIcon(app: window.app, size: 22)
                }
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .kestrelGlass(Capsule())
                .offset(y: 16)
                .allowsHitTesting(false)
            }
            .contextMenu { KWindowMenuItems(window: window) }
            .frame(width: size.width, height: size.height)
            .position(x: slot.midX, y: slot.midY)
            .offset(y: pulled)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(window.minimized ? "\(window.app.name), minimized" : window.app.name)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { pick(window) }
            .accessibilityAction(named: "Close") { close(window) }
    }

    private func controls(_ windows: [KWindow]) -> some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                if os.usesWindows && windows.count > 1 {
                    Button("Tile All", systemImage: "rectangle.split.2x2") {
                        os.tileAll()
                        os.toggleExpose()
                    }
                }
                if !windows.isEmpty {
                    Button("Minimize All", systemImage: "arrow.down.right.and.arrow.up.left") {
                        os.minimizeAll()
                        os.toggleExpose()
                    }
                    Button("Close All", systemImage: "xmark.circle", role: .destructive) {
                        for window in os.windows { os.close(window.id) }
                        os.toggleExpose()
                    }
                }
            }
            .buttonStyle(.glass)
            .controlSize(.large)
        }
        .padding(.bottom, 20)
    }

    private func pick(_ window: KWindow) {
        KDevice.tap()
        os.focusWindow(window.id)
        os.toggleExpose()
    }

    private func close(_ window: KWindow) {
        KDevice.tap()
        os.close(window.id)
    }

    /// Drag a window up to close it.
    private func throwAway(_ window: KWindow) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                drag.window = window.id
                let y = value.translation.height
                // Pulling down only stretches a little.
                drag.offset = y < 0 ? y : y * 0.2
            }
            .onEnded { value in
                if value.translation.height < -110 || value.predictedEndTranslation.height < -320 {
                    withAnimation(.easeOut(duration: 0.22)) { drag.offset = -900 }
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(200))
                        os.close(window.id)
                        drag.window = nil
                        drag.offset = 0
                    }
                } else {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) { drag.offset = 0 }
                }
            }
    }
}
