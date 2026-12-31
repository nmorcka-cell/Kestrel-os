// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import PencilKit
import UniformTypeIdentifiers

/// The canvas always uses the same paper size. Resizing the Kestrel window
/// changes zoom only, so a portrait rotation never crops the saved drawing.
@available(iOS 26.0, *)
@MainActor
private final class KSketchBook: NSObject, ObservableObject, PKCanvasViewDelegate {
    static let paper = CGSize(width: 1536, height: 1152)
    let canvas = PKCanvasView()
    @Published var problem: String?
    @Published var hasInk = false
    @Published var canUndo = false
    @Published var canRedo = false
    private var save: Task<Void, Never>?
    private var dirty = false
    private var loadFailed = false
    private let folder = URL.documentsDirectory.appending(path: "Kestrel/Sketches", directoryHint: .isDirectory)
    private var url: URL { folder.appending(path: "Paper.drawing") }

    override init() {
        super.init()
        canvas.drawingPolicy = .anyInput
        canvas.overrideUserInterfaceStyle = .light
        canvas.backgroundColor = .white
        canvas.isOpaque = true
        canvas.isScrollEnabled = false
        canvas.contentInsetAdjustmentBehavior = .never
        canvas.contentSize = Self.paper
        canvas.minimumZoomScale = 0.01
        canvas.maximumZoomScale = 3
        if FileManager.default.fileExists(atPath: url.path) {
            do { canvas.drawing = try PKDrawing(data: Data(contentsOf: url)) }
            catch {
                loadFailed = true
                problem = "The original drawing couldn’t be read. It is still in Files. Export this session as a PNG to keep it."
            }
        }
        hasInk = !canvas.drawing.strokes.isEmpty
        canvas.delegate = self
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        dirty = true
        updateHistory()
        save?.cancel()
        save = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            self?.persist()
            self?.updateHistory()
        }
    }

    func updateHistory() {
        hasInk = !canvas.drawing.strokes.isEmpty
        canUndo = canvas.undoManager?.canUndo ?? false
        canRedo = canvas.undoManager?.canRedo ?? false
    }

    func persist() {
        guard dirty, !loadFailed else { return }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try canvas.drawing.dataRepresentation().write(to: url, options: .atomic)
            dirty = false
        } catch { problem = error.localizedDescription }
    }

    func replace(_ drawing: PKDrawing) {
        let old = canvas.drawing
        canvas.undoManager?.registerUndo(withTarget: self) { owner in owner.replace(old) }
        canvas.drawing = drawing
        canvasViewDrawingDidChange(canvas)
    }

    func png() -> Data? {
        let bounds = CGRect(origin: .zero, size: Self.paper)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let traits = UITraitCollection(userInterfaceStyle: .light)
        var result: Data?
        traits.performAsCurrent {
            let image = canvas.drawing.image(from: bounds, scale: 1)
            result = UIGraphicsImageRenderer(size: Self.paper, format: format).pngData { renderer in
                UIColor.white.setFill()
                renderer.fill(bounds)
                image.draw(in: bounds)
            }
        }
        return result
    }
}

@available(iOS 26.0, *)
private struct KSketchPaper: UIViewRepresentable {
    let book: KSketchBook
    let width: CGFloat
    let ink: Color
    let thickness: CGFloat
    let tool: String

    func makeUIView(context: Context) -> PKCanvasView { book.canvas }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        let scale = max(0.01, min(3, width / KSketchBook.paper.width))
        if abs(canvas.zoomScale - scale) > 0.0001 {
            canvas.setZoomScale(scale, animated: false)
            canvas.contentOffset = .zero
        }
        let desired: PKTool
        switch tool {
        case "Eraser": desired = PKEraserTool(.vector)
        case "Marker": desired = PKInkingTool(.marker, color: UIColor(ink), width: thickness + 12)
        case "Pencil": desired = PKInkingTool(.pencil, color: UIColor(ink), width: thickness)
        default: desired = PKInkingTool(.pen, color: UIColor(ink), width: thickness)
        }
        canvas.tool = desired
    }
}

@available(iOS 26.0, *)
struct KSketchPadApp: View {
    @StateObject private var book = KSketchBook()
    @Environment(\.scenePhase) private var phase
    @State private var ink = Color(red: 0.11, green: 0.15, blue: 0.23)
    @State private var width = 6.0
    @State private var tool = "Pen"
    @State private var clearing = false
    @State private var exporting = false
    @State private var png: CreativePNG?
    private let tools = ["Pen", "Pencil", "Marker", "Eraser"]

    private var actions: some View {
        HStack(spacing: 12) {
            Menu {
                Picker("Tool", selection: $tool) {
                    ForEach(tools, id: \.self) { Text($0).tag($0) }
                }
            } label: {
                Label(tool, systemImage: tool == "Eraser" ? "eraser" : "pencil.tip")
                    .font(.headline)
            }
            Spacer(minLength: 2)
            Button { book.canvas.undoManager?.undo(); book.updateHistory() } label: {
                Image(systemName: "arrow.uturn.backward").frame(width: 36, height: 44)
            }.disabled(!book.canUndo).accessibilityLabel("Undo")
            Button { book.canvas.undoManager?.redo(); book.updateHistory() } label: {
                Image(systemName: "arrow.uturn.forward").frame(width: 36, height: 44)
            }.disabled(!book.canRedo).accessibilityLabel("Redo")
            Button { clearing = true } label: {
                Image(systemName: "trash").frame(width: 36, height: 44)
            }.disabled(!book.hasInk).accessibilityLabel("Clear paper")
            Button {
                guard let data = book.png() else { book.problem = "Couldn’t prepare a PNG."; return }
                png = CreativePNG(data)
                exporting = true
            } label: {
                Image(systemName: "square.and.arrow.up").frame(width: 36, height: 44)
            }.disabled(!book.hasInk).accessibilityLabel("Export PNG")
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            actions
            GeometryReader { space in
                let w = min(space.size.width, space.size.height * 4 / 3)
                KSketchPaper(book: book, width: w, ink: ink, thickness: width, tool: tool)
                    .frame(width: w, height: w * 0.75)
                    .clipped()
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    .position(x: space.size.width / 2, y: space.size.height / 2)
            }
            if tool == "Eraser" {
                Text("Touch a stroke to erase it.").foregroundStyle(.secondary).frame(height: 44)
            } else {
                HStack(spacing: 16) {
                    ColorPicker("Ink", selection: $ink, supportsOpacity: false).labelsHidden()
                    Circle().fill(ink).frame(width: 4, height: 4)
                    Slider(value: $width, in: 2...22, step: 1).accessibilityLabel("Stroke width")
                    Circle().fill(ink).frame(width: 20, height: 20)
                }.frame(maxWidth: 470, minHeight: 44)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
        .onChange(of: phase) { _, newValue in if newValue != .active { book.persist() } }
        .onDisappear { book.persist() }
        .alert("Clear this drawing?", isPresented: $clearing) {
            Button("Clear", role: .destructive) { book.replace(PKDrawing()) }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Sketch Pad", isPresented: Binding(get: { book.problem != nil }, set: { if !$0 { book.problem = nil } })) {
            Button("OK") { book.problem = nil }
        } message: { Text(book.problem ?? "") }
        .fileExporter(isPresented: $exporting, document: png, contentType: .png, defaultFilename: "Sketch") { result in
            if case .failure(let error) = result { book.problem = error.localizedDescription }
            png = nil
        }
    }
}
