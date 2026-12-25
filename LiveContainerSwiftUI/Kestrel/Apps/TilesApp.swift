import SwiftUI

@available(iOS 26.0, *)
struct TilesApp: View {
    @AppStorage("app.tiles.best") private var best = 0
    @State private var grid: [[Int]] = Array(repeating: Array(repeating: 0, count: 4), count: 4)
    @State private var score = 0
    @State private var over = false
    @State private var won = false
    @State private var started = false

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                ScoreBox(title: "SCORE", value: score)
                ScoreBox(title: "BEST", value: best)
                Spacer()
                Button("New Game") { newGame() }
                    .buttonStyle(.glassProminent)
            }
            .frame(maxWidth: 480)
            .padding(.horizontal)

            Text("Swipe to slide the tiles. Match numbers to reach 2048.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                let gap: CGFloat = 10
                let tile = (side - gap * 5) / 4
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(red: 0.73, green: 0.68, blue: 0.63))
                    VStack(spacing: gap) {
                        ForEach(0..<4, id: \.self) { r in
                            HStack(spacing: gap) {
                                ForEach(0..<4, id: \.self) { c in
                                    TileView(value: grid[r][c], size: tile)
                                }
                            }
                        }
                    }
                    if over || won {
                        VStack(spacing: 10) {
                            Text(won ? "You made 2048!" : "No more moves")
                                .font(.title.bold())
                            Button(won ? "Keep Going" : "Try Again") {
                                if won { withAnimation { won = false } } else { newGame() }
                            }
                            .buttonStyle(.glassProminent)
                        }
                        .padding(24)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                }
                .frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 480)
            .padding(.horizontal)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onEnded { value in
                        if let d = Direction.from(translation: value.translation) { move(d) }
                    }
            )
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        .onAppear { if !started { newGame() } }
    }

    private func newGame() {
        grid = Array(repeating: Array(repeating: 0, count: 4), count: 4)
        score = 0
        over = false
        won = false
        started = true
        addRandomTile()
        addRandomTile()
    }

    private func addRandomTile() {
        var empty: [GridPoint] = []
        for r in 0..<4 {
            for c in 0..<4 where grid[r][c] == 0 {
                empty.append(GridPoint(x: c, y: r))
            }
        }
        guard let spot = empty.randomElement() else { return }
        grid[spot.y][spot.x] = Int.random(in: 0..<10) == 0 ? 4 : 2
    }

    /// The cells of each line, ordered from the edge the tiles slide toward.
    private func lines(for direction: Direction) -> [[GridPoint]] {
        (0..<4).map { i in
            (0..<4).map { j -> GridPoint in
                switch direction {
                case .left: return GridPoint(x: j, y: i)
                case .right: return GridPoint(x: 3 - j, y: i)
                case .up: return GridPoint(x: i, y: j)
                case .down: return GridPoint(x: i, y: 3 - j)
                }
            }
        }
    }

    private func move(_ direction: Direction) {
        guard !over, !won else { return }
        var newGrid = grid
        var gained = 0
        for line in lines(for: direction) {
            let values = line.map { grid[$0.y][$0.x] }.filter { $0 != 0 }
            var merged: [Int] = []
            var k = 0
            while k < values.count {
                if k + 1 < values.count && values[k] == values[k + 1] {
                    merged.append(values[k] * 2)
                    gained += values[k] * 2
                    k += 2
                } else {
                    merged.append(values[k])
                    k += 1
                }
            }
            while merged.count < 4 { merged.append(0) }
            for (index, point) in line.enumerated() {
                newGrid[point.y][point.x] = merged[index]
            }
        }
        guard newGrid != grid else { return }
        withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
            grid = newGrid
            score += gained
            best = max(best, score)
            addRandomTile()
        }
        if grid.joined().contains(2048) && !won {
            withAnimation { won = true }
        }
        if !canMove() {
            withAnimation { over = true }
        }
    }

    private func canMove() -> Bool {
        for r in 0..<4 {
            for c in 0..<4 {
                if grid[r][c] == 0 { return true }
                if c < 3 && grid[r][c] == grid[r][c + 1] { return true }
                if r < 3 && grid[r][c] == grid[r + 1][c] { return true }
            }
        }
        return false
    }
}

@available(iOS 26.0, *)
struct TileView: View {
    let value: Int
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(background)
            .frame(width: size, height: size)
            .overlay {
                if value > 0 {
                    Text("\(value)")
                        .font(.system(size: size * (value < 100 ? 0.45 : value < 1000 ? 0.36 : 0.28), weight: .bold, design: .rounded))
                        .foregroundStyle(value <= 4 ? Color(red: 0.47, green: 0.43, blue: 0.40) : .white)
                        .transition(.scale)
                }
            }
    }

    private var background: Color {
        switch value {
        case 0: return Color(red: 0.80, green: 0.76, blue: 0.71)
        case 2: return Color(red: 0.93, green: 0.89, blue: 0.85)
        case 4: return Color(red: 0.93, green: 0.88, blue: 0.78)
        case 8: return Color(red: 0.95, green: 0.69, blue: 0.47)
        case 16: return Color(red: 0.96, green: 0.58, blue: 0.39)
        case 32: return Color(red: 0.96, green: 0.49, blue: 0.37)
        case 64: return Color(red: 0.96, green: 0.37, blue: 0.23)
        case 128: return Color(red: 0.93, green: 0.81, blue: 0.45)
        case 256: return Color(red: 0.93, green: 0.80, blue: 0.38)
        case 512: return Color(red: 0.93, green: 0.78, blue: 0.31)
        case 1024: return Color(red: 0.93, green: 0.77, blue: 0.25)
        default: return Color(red: 0.93, green: 0.76, blue: 0.18)
        }
    }
}

@available(iOS 26.0, *)
struct ScoreBox: View {
    let title: String
    let value: Int

    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2.bold()).opacity(0.8)
            Text("\(value)").font(.headline).monospacedDigit()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Color(red: 0.73, green: 0.68, blue: 0.63), in: RoundedRectangle(cornerRadius: 8))
    }
}
