// Pixel Pad • 2026-12-31
// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import UniformTypeIdentifiers

@available(iOS 26.0, *)
struct CreativePNG: FileDocument {
    static var readableContentTypes: [UTType] { [.png] }
    let bytes: Data
    init(_ bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}

@available(iOS 26.0, *)
extension PixelGrid {
    static func swatch(_ value: UInt32) -> Color {
        Color(.sRGB, red: Double((value >> 24) & 255) / 255,
              green: Double((value >> 16) & 255) / 255,
              blue: Double((value >> 8) & 255) / 255, opacity: Double(value & 255) / 255)
    }

    /// No resampling. One logical pixel is a whole square of device pixels.
    func image(scale: Int) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.scale = 1
        let length = CGFloat(side * scale)
        return UIGraphicsImageRenderer(size: CGSize(width: length, height: length), format: format).image { context in
            context.cgContext.setShouldAntialias(false)
            for (i, cell) in cells.enumerated() where cell != 0 {
                UIColor(Self.swatch(cell)).setFill()
                context.fill(CGRect(x: (i % side) * scale, y: (i / side) * scale, width: scale, height: scale))
            }
        }
    }
}

@available(iOS 26.0, *)
struct PixelPadApp: View {
    enum Brush: String, CaseIterable {
        case draw = "Pencil", erase = "Eraser", bucket = "Fill", pick = "Sample"
        var symbol: String {
            switch self {
            case .draw: "pencil.tip"
            case .erase: "eraser.fill"
            case .bucket: "paintbrush.fill"
            case .pick: "eyedropper"
            }
        }
    }
    private static let key = "kestrel.creative.pixelPad.v1"
    private static let palette: [UInt32] = [
        0x1C2139FF, 0x6459FFFF, 0x2878FDFF, 0x00CDEBFF, 0x14D5A5FF, 0xA1E85DFF,
        0xFFDC60FF, 0xFF924BFF, 0xFE5159FF, 0xFA5FB1FF, 0xBD78FFFF, 0xFFFFFFFF
    ]
    @Environment(\.scenePhase) private var phase
    @State private var grid = Self.load()
    @State private var color: UInt32 = 0x6459FFFF
    @State private var brush: Brush = .draw
    @State private var mirrored = false
    @State private var showLines = true
    @State private var previous: Int?
    @State private var original: PixelGrid?
    @State private var undo: [PixelGrid] = []
    @State private var redo: [PixelGrid] = []
    @State private var export: CreativePNG?
    @State private var saving = false
    @State private var choosingIcon = false
    @State private var error: String?

    private static func load() -> PixelGrid {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(PixelGrid.self, from: data) { return saved }
        return PixelGrid(side: 16)
    }

    private func store() {
        if let data = try? JSONEncoder().encode(grid) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    private func replace(with other: PixelGrid) {
        guard grid != other else { return }
        let before = grid
        grid = other
        remember(before)
    }

    private func remember(_ before: PixelGrid) {
        guard grid != before else { return }
        if undo.count >= 60 { undo.removeFirst() }
        undo.append(before)
        redo.removeAll()
        store()
    }

    private func touch(_ point: CGPoint, length: CGFloat) {
        guard length > 0, point.x >= 0, point.y >= 0, point.x < length, point.y < length else {
            previous = nil
            return
        }
        let n = grid.side
        let x = min(n - 1, Int(point.x / length * CGFloat(n)))
        let y = min(n - 1, Int(point.y / length * CGFloat(n)))
        let i = y * n + x
        guard previous != i else { return }
        if original == nil { original = grid }
        switch brush {
        case .draw, .erase:
            grid.stroke(from: previous ?? i, to: i, color: brush == .draw ? color : 0, mirror: mirrored)
        case .bucket:
            if previous == nil { grid.fill(at: i, color: color) }
        case .pick:
            if grid.cells[i] != 0 { color = grid.cells[i] }
        }
        previous = i
    }

    private func finish() {
        if let original { remember(original) }
        original = nil
        previous = nil
        if brush == .pick { brush = .draw }
    }

    private func savePNG(scale: Int) {
        guard let data = grid.image(scale: scale).pngData() else {
            error = "The canvas could not be exported."
            return
        }
        export = CreativePNG(data)
        saving = true
    }

    private var canvas: some View {
        GeometryReader { geo in
            let length = min(geo.size.width, geo.size.height)
            Canvas { context, size in
                let s = size.width / CGFloat(grid.side)
                let thin = min(0.65, s * 0.05)
                for (i, cell) in grid.cells.enumerated() {
                    let x = i % grid.side, y = i / grid.side
                    let rect = CGRect(x: CGFloat(x) * s, y: CGFloat(y) * s, width: s, height: s)
                    let check = Color(white: (x + y).isMultiple(of: 2) ? 0.92 : 0.83)
                    context.fill(Path(rect), with: .color(cell == 0 ? check : PixelGrid.swatch(cell)),
                                 style: FillStyle(antialiased: false))
                    if showLines {
                        context.stroke(Path(rect), with: .color(.black.opacity(0.13)), lineWidth: thin)
                    }
                }
            }
            .frame(width: length, height: length)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
            .accessibilityLabel("Drawing grid, \(grid.side) by \(grid.side)")
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { touch($0.location, length: length) }
                .onEnded { _ in finish() })
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }

    private var tools: some View {
        HStack(spacing: 4) {
            ForEach(Brush.allCases, id: \.self) { tool in
                Button { brush = tool } label: {
                    Image(systemName: tool.symbol)
                        .frame(width: 44, height: 44)
                        .background(brush == tool ? Color.accentColor.opacity(0.18) : .clear, in: Circle())
                }
                .accessibilityLabel(tool.rawValue)
                .accessibilityAddTraits(brush == tool ? .isSelected : [])
            }
            Divider().frame(height: 24)
            Button { mirrored.toggle() } label: {
                Image(systemName: "rectangle.split.2x1")
                    .frame(width: 44, height: 44)
                    .background(mirrored ? Color.accentColor.opacity(0.18) : .clear, in: Circle())
            }
            .accessibilityLabel("Mirror pencil and eraser")
            .accessibilityValue(mirrored ? "On" : "Off")
            Button { showLines.toggle() } label: {
                Image(systemName: "grid").frame(width: 44, height: 44)
                    .background(showLines ? Color.accentColor.opacity(0.18) : .clear, in: Circle())
            }
            .accessibilityLabel("Grid lines")
            .accessibilityValue(showLines ? "On" : "Off")
        }
        .buttonStyle(.plain)
        .padding(4)
        .background(.thinMaterial, in: Capsule())
    }

    private var colors: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 37, maximum: 52), spacing: 3)], spacing: 4) {
            ForEach(Self.palette, id: \.self) { swatch in
                Button {
                    color = swatch
                    if brush != .bucket { brush = .draw }
                } label: {
                    Circle().fill(PixelGrid.swatch(swatch))
                        .overlay(Circle().stroke(.black.opacity(0.10)))
                        .frame(width: 29, height: 29)
                        .padding(3)
                        .overlay(Circle().stroke(Color.primary, lineWidth: color == swatch ? 2 : 0))
                        .frame(height: 40)
                }
                .accessibilityLabel(String(format: "Color #%06X", swatch >> 8))
                .accessibilityAddTraits(color == swatch ? .isSelected : [])
            }
        }
        .frame(maxWidth: 515)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Menu {
                ForEach([16, 32, 64], id: \.self) { n in
                    Button("New \(n) × \(n)") { replace(with: PixelGrid(side: n)) }
                }
                Divider()
                Button("Rotate right", systemImage: "rotate.right") { replace(with: grid.rotated()) }
                Button("Clear canvas", systemImage: "trash", role: .destructive) {
                    replace(with: PixelGrid(side: grid.side))
                }.disabled(grid.blank)
            } label: {
                HStack(spacing: 6) {
                    Text("\(grid.side) × \(grid.side)").monospacedDigit()
                    Image(systemName: "chevron.down").font(.caption.bold())
                }
                .frame(minHeight: 44)
            }
            Spacer(minLength: 0)
            Button {
                if let last = undo.popLast() { redo.append(grid); grid = last; store() }
            } label: { Image(systemName: "arrow.uturn.backward").frame(width: 36, height: 44) }
                .disabled(undo.isEmpty).accessibilityLabel("Undo")
            Button {
                if let next = redo.popLast() { undo.append(grid); grid = next; store() }
            } label: { Image(systemName: "arrow.uturn.forward").frame(width: 36, height: 44) }
                .disabled(redo.isEmpty).accessibilityLabel("Redo")
            Menu {
                Button("PNG · \(grid.side) × \(grid.side)") { savePNG(scale: 1) }
                Button("PNG · 1024 × 1024") { savePNG(scale: 1024 / grid.side) }
                Button("Use as an icon", systemImage: "app") { choosingIcon = true }
            } label: {
                Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Export PNG")
            .disabled(grid.blank)
        }
        .font(.headline)
    }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > 690 && proxy.size.width > proxy.size.height * 1.1
            VStack(spacing: 10) {
                toolbar
                if wide {
                    HStack(spacing: 24) {
                        canvas
                        VStack(spacing: 18) {
                            tools
                            colors
                            Text(brush.rawValue + (mirrored && (brush == .draw || brush == .erase) ? "  ·  Mirror" : ""))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        }.frame(width: 312)
                    }
                } else {
                    canvas
                    tools
                    colors
                }
            }
            .padding(.horizontal, proxy.size.width < 360 ? 6 : 16)
            .padding(.bottom, 12)
        }
        .onChange(of: phase) { _, state in if state != .active { finish() } }
        .onDisappear { finish() }
        .sheet(isPresented: $choosingIcon) {
            CreativeIconChooser { grid.image(scale: 1024 / grid.side).pngData() }
        }
        .fileExporter(isPresented: $saving, document: export, contentType: .png, defaultFilename: "Pixel Pad") { result in
            if case .failure(let reason) = result { error = reason.localizedDescription }
            export = nil
        }
        .alert("Couldn’t export", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
    }
}
