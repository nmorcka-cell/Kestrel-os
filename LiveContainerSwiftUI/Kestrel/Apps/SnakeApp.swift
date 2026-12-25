import SwiftUI

@available(iOS 26.0, *)
struct GridPoint: Hashable {
    var x: Int
    var y: Int
}

@available(iOS 26.0, *)
struct SnakeApp: View {
    private let columns = 18
    private let rows = 18

    @AppStorage("app.snake.best") private var best = 0
    @State private var snake: [GridPoint] = []
    @State private var direction: Direction = .right
    @State private var queued: Direction = .right
    @State private var food = GridPoint(x: 12, y: 9)
    @State private var running = false
    @State private var gameOver = false
    @State private var score = 0
    @FocusState private var focused: Bool

    private let ticker = Timer.publish(every: 0.13, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Label("\(score)", systemImage: "star.fill")
                Spacer()
                Label("Best \(best)", systemImage: "trophy.fill")
            }
            .font(.headline)
            .padding(.horizontal)
            .frame(maxWidth: 520)

            board
                .aspectRatio(CGFloat(columns) / CGFloat(rows), contentMode: .fit)
                .frame(maxWidth: 520)
                .padding(.horizontal)
                .gesture(
                    DragGesture(minimumDistance: 15)
                        .onEnded { value in
                            if let d = Direction.from(translation: value.translation) { turn(d) }
                        }
                )

            DPad { turn($0) }

            Button {
                start()
            } label: {
                Text(running ? "Restart" : (gameOver ? "Play Again" : "Start"))
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
            .tint(.green)
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.upArrow) { turn(.up); return .handled }
        .onKeyPress(.downArrow) { turn(.down); return .handled }
        .onKeyPress(.leftArrow) { turn(.left); return .handled }
        .onKeyPress(.rightArrow) { turn(.right); return .handled }
        .onAppear {
            focused = true
            if snake.isEmpty { reset() }
        }
        .onReceive(ticker) { _ in tick() }
    }

    private var board: some View {
        Canvas { context, size in
            let cell = min(size.width / CGFloat(columns), size.height / CGFloat(rows))
            let boardRect = CGRect(x: 0, y: 0, width: cell * CGFloat(columns), height: cell * CGFloat(rows))
            context.fill(Path(roundedRect: boardRect, cornerRadius: 14), with: .color(Color(red: 0.08, green: 0.16, blue: 0.10)))

            let foodRect = CGRect(x: CGFloat(food.x) * cell, y: CGFloat(food.y) * cell, width: cell, height: cell).insetBy(dx: cell * 0.15, dy: cell * 0.15)
            context.fill(Path(ellipseIn: foodRect), with: .color(.red))

            for (index, part) in snake.enumerated() {
                let rect = CGRect(x: CGFloat(part.x) * cell, y: CGFloat(part.y) * cell, width: cell, height: cell).insetBy(dx: 1, dy: 1)
                let color: Color = index == 0 ? Color(red: 0.6, green: 1.0, blue: 0.5) : Color(red: 0.3, green: 0.85, blue: 0.4)
                context.fill(Path(roundedRect: rect, cornerRadius: cell * 0.3), with: .color(color))
            }
        }
        .overlay {
            if gameOver {
                VStack(spacing: 6) {
                    Text("Game Over").font(.largeTitle.bold())
                    Text("Score \(score)").font(.title3)
                }
                .foregroundStyle(.white)
                .padding(24)
                .kestrelGlass(RoundedRectangle(cornerRadius: 24, style: .continuous), tint: .black.opacity(0.35))
            } else if !running {
                Text("Swipe, use the arrows, or press Start")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    private func reset() {
        snake = [GridPoint(x: 5, y: 9), GridPoint(x: 4, y: 9), GridPoint(x: 3, y: 9)]
        direction = .right
        queued = .right
        score = 0
        placeFood()
    }

    private func start() {
        reset()
        gameOver = false
        running = true
        focused = true
    }

    private func turn(_ d: Direction) {
        guard d != direction.opposite else { return }
        queued = d
        if !running && !gameOver {
            running = true
        }
    }

    private func placeFood() {
        let free = (0..<columns).flatMap { x in (0..<rows).map { y in GridPoint(x: x, y: y) } }
            .filter { !snake.contains($0) }
        food = free.randomElement() ?? GridPoint(x: 0, y: 0)
    }

    private func tick() {
        guard running, !gameOver, let head = snake.first else { return }
        direction = queued
        var next = head
        switch direction {
        case .up: next.y -= 1
        case .down: next.y += 1
        case .left: next.x -= 1
        case .right: next.x += 1
        }
        let hitsWall = next.x < 0 || next.y < 0 || next.x >= columns || next.y >= rows
        if hitsWall || snake.dropLast().contains(next) {
            running = false
            withAnimation { gameOver = true }
            best = max(best, score)
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            return
        }
        snake.insert(next, at: 0)
        if next == food {
            score += 1
            best = max(best, score)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            placeFood()
        } else {
            snake.removeLast()
        }
    }
}

@available(iOS 26.0, *)
struct DPad: View {
    let action: (Direction) -> Void

    var body: some View {
        VStack(spacing: 6) {
            arrow(.up, "chevron.up")
            HStack(spacing: 54) {
                arrow(.left, "chevron.left")
                arrow(.right, "chevron.right")
            }
            arrow(.down, "chevron.down")
        }
    }

    private func arrow(_ d: Direction, _ symbol: String) -> some View {
        Button {
            action(d)
        } label: {
            Image(systemName: symbol)
                .font(.title2.bold())
                .frame(width: 54, height: 54)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .kestrelGlass(RoundedRectangle(cornerRadius: 16, style: .continuous), interactive: true)
    }
}
