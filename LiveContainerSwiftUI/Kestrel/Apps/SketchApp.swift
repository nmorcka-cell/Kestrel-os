import SwiftUI
import PencilKit

/// Lets SwiftUI buttons reach the PencilKit canvas for undo, redo and clear.
@available(iOS 26.0, *)
@MainActor
final class CanvasController: ObservableObject {
    weak var canvas: PKCanvasView?

    func undo() { canvas?.undoManager?.undo() }
    func redo() { canvas?.undoManager?.redo() }
    func clear() { canvas?.drawing = PKDrawing() }
}

@available(iOS 26.0, *)
struct SketchApp: View {
    enum Tool: String, CaseIterable, Identifiable {
        case pen, marker, pencil, eraser
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .pen: return "pencil.tip"
            case .marker: return "highlighter"
            case .pencil: return "pencil"
            case .eraser: return "eraser"
            }
        }
    }

    @AppStorage("app.sketch") private var savedDrawing = Data()
    @StateObject private var controller = CanvasController()
    @State private var tool: Tool = .pen
    @State private var colorIndex = 0
    @State private var width: CGFloat = 6
    @State private var confirmClear = false

    private let palette: [Color] = [.primary, .red, .orange, .yellow, .green, .blue, .purple, .pink, .brown]

    private var pkTool: PKTool {
        let ui = UIColor(palette[colorIndex])
        switch tool {
        case .pen: return PKInkingTool(.pen, color: ui, width: width)
        case .marker: return PKInkingTool(.marker, color: ui, width: width * 3)
        case .pencil: return PKInkingTool(.pencil, color: ui, width: width)
        case .eraser: return PKEraserTool(.vector)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                ForEach(Tool.allCases) { t in
                    Button {
                        tool = t
                    } label: {
                        Image(systemName: t.symbol)
                            .font(.title3)
                            .frame(width: 40, height: 40)
                            .background(tool == t ? Color.accentColor.opacity(0.2) : Color.clear, in: Circle())
                    }
                }
                Divider().frame(height: 28)
                Button { controller.undo() } label: { Image(systemName: "arrow.uturn.backward").font(.title3) }
                Button { controller.redo() } label: { Image(systemName: "arrow.uturn.forward").font(.title3) }
                Button(role: .destructive) { confirmClear = true } label: { Image(systemName: "trash").font(.title3) }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .kestrelGlass(Capsule())
            .padding(.vertical, 8)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(palette.indices, id: \.self) { i in
                        Circle()
                            .fill(palette[i])
                            .frame(width: 30, height: 30)
                            .overlay(Circle().stroke(Color.accentColor, lineWidth: colorIndex == i ? 3 : 0).padding(-4))
                            .onTapGesture { colorIndex = i }
                    }
                    Slider(value: $width, in: 1...30)
                        .frame(width: 140)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
            }

            Divider()

            PencilCanvas(controller: controller,
                         initialData: savedDrawing,
                         tool: pkTool) { drawing in
                savedDrawing = drawing.dataRepresentation()
            }
            .background(Color(.systemBackground))
        }
        .confirmationDialog("Clear the whole sketch?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear Sketch", role: .destructive) { controller.clear() }
        }
    }
}

@available(iOS 26.0, *)
struct PencilCanvas: UIViewRepresentable {
    let controller: CanvasController
    let initialData: Data
    let tool: PKTool
    let onChange: (PKDrawing) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.drawingPolicy = .anyInput
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        if let drawing = try? PKDrawing(data: initialData) {
            canvas.drawing = drawing
        }
        canvas.tool = tool
        canvas.delegate = context.coordinator
        controller.canvas = canvas
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        canvas.tool = tool
        context.coordinator.onChange = onChange
    }

    @MainActor
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var onChange: (PKDrawing) -> Void

        init(onChange: @escaping (PKDrawing) -> Void) {
            self.onChange = onChange
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            onChange(canvasView.drawing)
        }
    }
}
