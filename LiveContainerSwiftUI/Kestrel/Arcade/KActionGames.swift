import SwiftUI

/// The four directions of a swipe.
@available(iOS 26.0, *)
private func swipe(_ size: CGSize, minimum: Double = 18) -> KSnake.Heading? {
    let x = Double(size.width), y = Double(size.height)
    guard max(abs(x), abs(y)) >= minimum else { return nil }
    return abs(x) > abs(y) ? (x > 0 ? .right : .left) : (y > 0 ? .down : .up)
}

@available(iOS 26.0, *)
private func heading(_ key: KeyEquivalent) -> KSnake.Heading? {
    switch key {
    case .upArrow: .up
    case .downArrow: .down
    case .leftArrow: .left
    case .rightArrow: .right
    default: nil
    }
}

@available(iOS 26.0, *)
struct KMergeGame: View {
    private static let savedKey = "app.arcade.merge"
    @State private var board = KMergeGame.saved()
    @FocusState private var hasKeys: Bool

    /// The game left open last time, or a new one.
    private static func saved() -> KMergeBoard {
        if let data = UserDefaults.standard.data(forKey: savedKey), let board = try? JSONDecoder().decode(KMergeBoard.self, from: data), board.cells.count == 16, !board.isOver {
            return board
        }
        var generator = SystemRandomNumberGenerator()
        return .new(using: &generator)
    }

    var body: some View {
        KGameFrame(facts: [("Score", board.score.formatted()), ("Biggest", "\(board.best)"), ("Best", (KGame.merge.best ?? 0).formatted())],
                   result: board.isOver ? "No More Moves" : nil, again: restart) {
            VStack(spacing: 10) {
                ForEach(0..<4) { row in
                    HStack(spacing: 10) {
                        ForEach(0..<4) { column in tile(board.cells[row * 4 + column]) }
                    }
                }
            }
            .padding(10)
            .aspectRatio(1, contentMode: .fit)
            .kCard(radius: 28, padding: nil)
            .gesture(DragGesture(minimumDistance: 18).onEnded { value in
                if let way = swipe(value.translation) { play(way) }
            })
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Board")
            .accessibilityAction(named: "Up") { play(.up) }
            .accessibilityAction(named: "Down") { play(.down) }
            .accessibilityAction(named: "Left") { play(.left) }
            .accessibilityAction(named: "Right") { play(.right) }
        } extra: {
            Text("Swipe, or use the arrow keys.").font(.subheadline).foregroundStyle(.secondary)
        }
        .focusable()
        .focused($hasKeys)
        .focusEffectDisabled()
        .onAppear { hasKeys = true }
        .onKeyPress(phases: .down) { press in
            guard let way = heading(press.key) else { return .ignored }
            play(way)
            return .handled
        }
    }

    private func tile(_ value: Int) -> some View {
        // Each doubling turns the color a little.
        let step = value > 0 ? Double(value.trailingZeroBitCount) : 0
        let color = Color(hue: (0.11 + step * 0.075).truncatingRemainder(dividingBy: 1), saturation: 0.62, brightness: 0.9)
        return RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(value == 0 ? AnyShapeStyle(.primary.opacity(0.07)) : AnyShapeStyle(color.gradient))
            .overlay {
                if value > 0 {
                    Text("\(value)")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.4)
                        .lineLimit(1)
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
                        .padding(4)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel(value == 0 ? "Empty" : "\(value)")
    }

    private func play(_ way: KSnake.Heading) {
        let move: KMergeBoard.Move = switch way {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        }
        var generator = SystemRandomNumberGenerator()
        var next = board
        guard next.play(move, using: &generator) else { return }
        KDevice.tap()
        withAnimation(.snappy(duration: 0.16)) { board = next }
        KGame.merge.record(next.score)
        if let data = try? JSONEncoder().encode(next) { UserDefaults.standard.set(data, forKey: Self.savedKey) }
    }

    private func restart() {
        var generator = SystemRandomNumberGenerator()
        UserDefaults.standard.removeObject(forKey: Self.savedKey)
        withAnimation(.snappy) { board = .new(using: &generator) }
    }
}

@available(iOS 26.0, *)
struct KSnakeGame: View {
    @State private var snake = KSnakeGame.fresh()
    @State private var isRunning = false
    @State private var isNewBest = false
    @AppStorage("app.arcade.snake.speed") private var speed = 1
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var hasKeys: Bool

    private static func fresh() -> KSnake {
        var generator = SystemRandomNumberGenerator()
        return KSnake(using: &generator)
    }

    var body: some View {
        KGameFrame(facts: [("Score", "\(snake.score)"), ("Best", "\(KGame.snake.best ?? 0)")],
                   result: snake.isOver ? (isNewBest ? "New Best: \(snake.score)" : "You Ate \(snake.score)") : nil, again: restart) {
            Canvas { drawing, size in
                let unit = size.width / Double(snake.size)
                func square(_ cell: KSnake.Cell, inset: Double) -> CGRect {
                    CGRect(x: Double(cell.x) * unit, y: Double(cell.y) * unit, width: unit, height: unit).insetBy(dx: unit * inset, dy: unit * inset)
                }
                drawing.fill(Path(ellipseIn: square(snake.food, inset: 0.12)), with: .color(.red))
                for (index, cell) in snake.body.enumerated() {
                    let fade = 1 - 0.5 * Double(index) / Double(max(1, snake.body.count))
                    drawing.fill(Path(roundedRect: square(cell, inset: 0.05), cornerRadius: unit * 0.3), with: .color(.green.opacity(fade)))
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .kCard(radius: 28, padding: 8)
            .overlay {
                if !isRunning && !snake.isOver {
                    Button("Start", systemImage: "play.fill") { isRunning = true }.buttonStyle(.borderedProminent).controlSize(.large)
                }
            }
            .gesture(DragGesture(minimumDistance: 14).onEnded { value in
                if let way = swipe(value.translation, minimum: 14) { turn(way) }
            })
            .accessibilityLabel("Snake board, score \(snake.score)")
        } extra: {
            Picker("Speed", selection: $speed) {
                Text("Slow").tag(0)
                Text("Normal").tag(1)
                Text("Fast").tag(2)
            }
            .pickerStyle(.segmented)
        }
        .focusable()
        .focused($hasKeys)
        .focusEffectDisabled()
        .onAppear { hasKeys = true }
        .onKeyPress(phases: .down) { press in
            guard let way = heading(press.key) else { return .ignored }
            turn(way)
            return .handled
        }
        .onChange(of: scenePhase) { if scenePhase != .active { isRunning = false } }
        .task(id: isRunning) {
            guard isRunning else { return }
            var generator = SystemRandomNumberGenerator()
            while !Task.isCancelled && !snake.isOver {
                try? await Task.sleep(for: .milliseconds([210, 140, 90][min(max(speed, 0), 2)]))
                guard !Task.isCancelled else { return }
                let before = snake.score
                snake.step(using: &generator)
                if snake.score > before { KDevice.tap() }
            }
            if snake.isOver {
                isNewBest = KGame.snake.record(snake.score)
                isRunning = false
            }
        }
    }

    private func turn(_ way: KSnake.Heading) {
        snake.turn(way)
        if !snake.isOver { isRunning = true }
    }

    private func restart() {
        isRunning = false
        isNewBest = false
        snake = Self.fresh()
    }
}

@available(iOS 26.0, *)
struct KMinefieldGame: View {
    private struct Level {
        let name: String
        let columns: Int
        let rows: Int
        let mines: Int
    }

    private static let levels = [Level(name: "Easy", columns: 8, rows: 8, mines: 9), Level(name: "Medium", columns: 10, rows: 12, mines: 20), Level(name: "Hard", columns: 12, rows: 15, mines: 34)]

    @AppStorage("app.arcade.mines.level") private var level = 0
    @State private var field = KMinefield(columns: 8, rows: 8, mineCount: 9)
    @State private var flagging = false
    @State private var started: Date?
    @State private var seconds: Int?

    var body: some View {
        KGameFrame(facts: [("Mines Left", "\(field.minesLeft)"), ("Easy Best", KGame.mines.best.map { "\($0)s" } ?? "–")],
                   result: result, again: restart) {
            VStack(spacing: 3) {
                ForEach(0..<field.rows, id: \.self) { row in
                    HStack(spacing: 3) {
                        ForEach(0..<field.columns, id: \.self) { column in square(row * field.columns + column) }
                    }
                }
            }
            .padding(10)
            .aspectRatio(Double(field.columns) / Double(field.rows), contentMode: .fit)
            .kCard(radius: 24, padding: nil)
        } extra: {
            HStack {
                Picker("Level", selection: $level) {
                    ForEach(Self.levels.indices, id: \.self) { Text(Self.levels[$0].name).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle(isOn: $flagging) { Label("Flag", systemImage: "flag.fill") }.toggleStyle(.button)
            }
        }
        .onAppear(perform: restart)
        .onChange(of: level) { restart() }
    }

    private var result: String? {
        switch field.state {
        case .playing: nil
        case .won: "Cleared in \(seconds ?? 0) Seconds"
        case .lost: "Boom!"
        }
    }

    private func square(_ cell: Int) -> some View {
        let isOpen = field.opened.contains(cell)
        let hasFlag = field.flags.contains(cell)
        let showsMine = field.state == .lost && field.mines.contains(cell)
        let number = isOpen ? field.number(at: cell) : 0
        return RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(showsMine ? AnyShapeStyle(Color.red.gradient) : isOpen ? AnyShapeStyle(.primary.opacity(0.06)) : AnyShapeStyle(.tint.opacity(0.55)))
            .overlay {
                Group {
                    if showsMine {
                        Image(systemName: "burst.fill").foregroundStyle(.white)
                    } else if hasFlag {
                        Image(systemName: "flag.fill").foregroundStyle(.red)
                    } else if number > 0 {
                        Text("\(number)").foregroundStyle([Color.blue, .green, .red, .purple, .orange, .teal, .pink, .gray][number - 1])
                    }
                }
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { flagging && !isOpen ? flag(cell) : open(cell) }
            .onLongPressGesture(minimumDuration: 0.3) { flag(cell) }
            .accessibilityElement()
            .accessibilityLabel(hasFlag ? "Flag" : isOpen ? (number == 0 ? "Empty" : "\(number)") : "Closed")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open(cell) }
            .accessibilityAction(named: "Flag") { flag(cell) }
    }

    private func open(_ cell: Int) {
        var generator = SystemRandomNumberGenerator()
        if started == nil { started = .now }
        withAnimation(.easeOut(duration: 0.12)) { field.open(cell, using: &generator) }
        guard field.state != .playing else { return }
        KDevice.tap(.medium)
        let time = Int(Date.now.timeIntervalSince(started ?? .now).rounded(.up))
        seconds = time
        // Only Easy keeps a best time, so it always compares the same game.
        if field.state == .won && level == 0 { KGame.mines.record(time, lowerIsBetter: true) }
    }

    private func flag(_ cell: Int) {
        KDevice.tap()
        field.toggleFlag(cell)
    }

    private func restart() {
        let picked = Self.levels[min(max(level, 0), Self.levels.count - 1)]
        field = KMinefield(columns: picked.columns, rows: picked.rows, mineCount: picked.mines)
        started = nil
        seconds = nil
    }
}
