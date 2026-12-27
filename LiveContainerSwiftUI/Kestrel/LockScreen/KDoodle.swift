//
//  KDoodle.swift
//  Kestrel OS
//
//  A doodle for the lock screen, and how alike two drawings are. Size and
//  place don't matter. The shape, the number of strokes, their order and
//  their direction do.
//
import SwiftUI

/// How close a doodle has to be.
enum KDoodleStrictness: String, Codable, CaseIterable, Identifiable {
    case relaxed, normal, strict

    var id: String { rawValue }

    var name: String {
        switch self {
        case .relaxed: return "Relaxed"
        case .normal: return "Normal"
        case .strict: return "Strict"
        }
    }

    /// Measured with 16 test shapes and shaky copies of them: careful copies
    /// score about 0.05 to 0.10, and different shapes 0.15 or more.
    var limit: Double {
        switch self {
        case .relaxed: return 0.150
        case .normal: return 0.125
        case .strict: return 0.100
        }
    }
}

struct KDoodle: Codable, Equatable {
    /// Strokes as x, y, x, y... moved to the middle and scaled to one unit.
    var strokes: [[Double]]
    private static let points = 96

    init?(_ drawn: [[CGPoint]]) {
        let lines = drawn.filter { !$0.isEmpty }
        let all = lines.flatMap { $0 }
        guard let left = all.map(\.x).min(), let right = all.map(\.x).max(),
              let top = all.map(\.y).min(), let bottom = all.map(\.y).max() else { return nil }
        let size = max(right - left, bottom - top)
        guard size > 1 else { return nil }
        let middle = CGPoint(x: (left + right) / 2, y: (top + bottom) / 2)
        let lengths = lines.map(Self.length)
        let total = max(lengths.reduce(0, +), 0.001)
        strokes = zip(lines, lengths).map { line, length in
            let count = max(4, Int((Double(Self.points) * length / total).rounded()))
            return Self.spread(line, count: count, length: length).flatMap { point in
                [Double((point.x - middle.x) / size), Double((point.y - middle.y) / size)]
            }
        }
    }

    /// The average gap between two drawings, plus a bit for lines that run
    /// another way. 0 is the same drawing.
    func distance(to other: KDoodle) -> Double {
        guard strokes.count == other.strokes.count else { return .infinity }
        var gap = 0.0, turn = 0.0, count = 0.0
        for (mine, theirs) in zip(strokes, other.strokes) {
            let a = Self.pairs(mine), b = Self.stretch(Self.pairs(theirs), to: mine.count / 2)
            guard a.count > 1, b.count == a.count else { return .infinity }
            for i in a.indices {
                gap += hypot(a[i].x - b[i].x, a[i].y - b[i].y)
                let j = min(i, a.count - 2)
                let u = CGVector(dx: a[j + 1].x - a[j].x, dy: a[j + 1].y - a[j].y)
                let v = CGVector(dx: b[j + 1].x - b[j].x, dy: b[j + 1].y - b[j].y)
                let size = hypot(u.dx, u.dy) * hypot(v.dx, v.dy)
                turn += 1 - (size > 0 ? (u.dx * v.dx + u.dy * v.dy) / size : 1)
                count += 1
            }
        }
        return count > 0 ? gap / count + 0.1 * turn / count : .infinity
    }

    /// Why a drawing is too easy to guess, or nil when it's fine.
    static func problem(with drawn: [[CGPoint]]) -> String? {
        guard let doodle = KDoodle(drawn) else { return "Draw something bigger." }
        if drawn.count > 12 { return "Use 12 strokes or fewer." }
        var turning = 0.0
        for stroke in doodle.strokes {
            let line = pairs(stroke)
            for i in line.indices.dropFirst().dropLast() {
                let a = atan2(line[i].y - line[i - 1].y, line[i].x - line[i - 1].x)
                let b = atan2(line[i + 1].y - line[i].y, line[i + 1].x - line[i].x)
                var d = abs(b - a)
                if d > .pi { d = 2 * .pi - d }
                turning += d
            }
        }
        // A straight line or a single small curve is anyone's first guess.
        if doodle.strokes.count == 1, turning < .pi * 0.9 { return "That's easy to guess. Add a curve, a corner or another stroke." }
        return nil
    }

    // MARK: Points

    private static func length(_ line: [CGPoint]) -> Double {
        zip(line, line.dropFirst()).reduce(0) { $0 + Double(hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y)) }
    }

    /// Points an equal way apart along the line, however fast it was drawn.
    private static func spread(_ line: [CGPoint], count: Int, length: Double) -> [CGPoint] {
        guard let first = line.first, let last = line.last else { return [] }
        guard length > 0, count > 1 else { return Array(repeating: first, count: count) }
        let step = length / Double(count - 1)
        var out = [first], previous = first, walked = 0.0
        for next in line.dropFirst() {
            var left = Double(hypot(next.x - previous.x, next.y - previous.y))
            while left > 0, walked + left >= step, out.count < count - 1 {
                let part = CGFloat((step - walked) / left)
                previous = CGPoint(x: previous.x + (next.x - previous.x) * part, y: previous.y + (next.y - previous.y) * part)
                out.append(previous)
                left = Double(hypot(next.x - previous.x, next.y - previous.y))
                walked = 0
            }
            walked += left
            previous = next
        }
        while out.count < count { out.append(last) }
        return out
    }

    private static func pairs(_ flat: [Double]) -> [CGPoint] {
        stride(from: 0, to: flat.count - 1, by: 2).map { CGPoint(x: flat[$0], y: flat[$0 + 1]) }
    }

    private static func stretch(_ line: [CGPoint], to count: Int) -> [CGPoint] {
        guard line.count != count, line.count > 1, count > 1 else { return line }
        return (0..<count).map { i in
            let place = Double(i) * Double(line.count - 1) / Double(count - 1)
            let j = min(Int(place), line.count - 2)
            let part = CGFloat(place - Double(j))
            return CGPoint(x: line[j].x + (line[j + 1].x - line[j].x) * part, y: line[j].y + (line[j + 1].y - line[j].y) * part)
        }
    }
}

/// Where you draw. It hands over the drawing when the pen rests.
@available(iOS 26.0, *)
struct KDoodleCanvas: View {
    var style: KPadStyle
    /// Shown faintly while empty.
    var hint: String
    var isEnabled = true
    let onDone: ([[CGPoint]]) -> Void
    @State private var strokes: [[CGPoint]] = []
    @State private var isDrawing = false
    @State private var rest: Task<Void, Never>?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 36, style: .continuous)
                .fill(.white.opacity(0.08))
                .strokeBorder(.white.opacity(0.22), lineWidth: 1)
            if strokes.isEmpty {
                Label(hint, systemImage: "scribble.variable")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.55))
                    .allowsHitTesting(false)
            }
            Canvas { context, size in
                style.draw(strokes, in: &context, size: size)
            }
            .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard isEnabled else { return }
                    rest?.cancel()
                    if isDrawing, !strokes.isEmpty {
                        strokes[strokes.count - 1].append(value.location)
                    } else {
                        isDrawing = true
                        strokes.append([value.location])
                    }
                }
                .onEnded { _ in
                    isDrawing = false
                    guard isEnabled else { return }
                    rest = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 800_000_000)
                        guard !Task.isCancelled, !isDrawing else { return }
                        let drawn = strokes
                        withAnimation(.easeOut(duration: 0.25)) { strokes = [] }
                        if !drawn.isEmpty { onDone(drawn) }
                    }
                }
        )
        .onDisappear { rest?.cancel() }
        .accessibilityElement()
        .accessibilityLabel("Drawing area")
        .accessibilityHint("Draw your doodle, or use the passcode button below")
        .accessibilityAddTraits(.allowsDirectInteraction)
    }
}

/// Dots to join with one line.
@available(iOS 26.0, *)
struct KPatternGrid: View {
    var style: KPadStyle
    var size = 3
    var isEnabled = true
    let onDone: ([Int]) -> Void
    @State private var path: [Int] = []
    @State private var finger: CGPoint?

    var body: some View {
        GeometryReader { proxy in
            let cell = min(proxy.size.width, proxy.size.height) / CGFloat(size)
            ZStack {
                Canvas { context, area in
                    var points = path.map { center($0, cell: cell) }
                    if let finger, !points.isEmpty { points.append(finger) }
                    style.draw(points.count > 1 ? [points] : [], in: &context, size: area)
                }
                ForEach(0..<(size * size), id: \.self) { index in
                    let isOn = path.contains(index) && style.ink != .hidden
                    Circle()
                        .fill(isOn ? style.inkTint : Color.white.opacity(0.85))
                        .frame(width: isOn ? 22 : 14, height: isOn ? 22 : 14)
                        .background { Circle().fill(.white.opacity(isOn ? 0.22 : 0.08)).frame(width: cell * 0.55, height: cell * 0.55) }
                        .animation(.snappy(duration: 0.15), value: isOn)
                        .position(center(index, cell: cell))
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard isEnabled else { return }
                        finger = value.location
                        visit(value.location, cell: cell)
                    }
                    .onEnded { _ in
                        let done = path
                        path = []
                        finger = nil
                        if isEnabled, done.count > 1 { onDone(done) }
                    }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Pattern of dots")
        .accessibilityHint("Join your dots, or use the passcode button below")
        .accessibilityAddTraits(.allowsDirectInteraction)
    }

    private func center(_ index: Int, cell: CGFloat) -> CGPoint {
        CGPoint(x: (CGFloat(index % size) + 0.5) * cell, y: (CGFloat(index / size) + 0.5) * cell)
    }

    private func visit(_ point: CGPoint, cell: CGFloat) {
        let column = Int(point.x / cell), row = Int(point.y / cell)
        guard point.x >= 0, point.y >= 0, column < size, row < size else { return }
        let index = row * size + column
        let middle = center(index, cell: cell)
        guard hypot(point.x - middle.x, point.y - middle.y) < cell * 0.32, !path.contains(index) else { return }
        // A line over a dot takes that dot along.
        if let last = path.last {
            let fromColumn = last % size, fromRow = last / size
            let across = column - fromColumn, down = row - fromRow
            let steps = greatest(abs(across), abs(down))
            if steps > 1 {
                for step in 1..<steps {
                    let passed = (fromRow + down / steps * step) * size + fromColumn + across / steps * step
                    if !path.contains(passed) { path.append(passed) }
                }
            }
        }
        path.append(index)
        KDevice.tap()
    }

    /// The greatest common divisor: how many equal steps the line has.
    private func greatest(_ a: Int, _ b: Int) -> Int { b == 0 ? a : greatest(b, a % b) }
}
