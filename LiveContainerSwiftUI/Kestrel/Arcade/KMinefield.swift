/// Minefield: open every square that has no mine. A number says how many
/// mines touch it.
struct KMinefield: Equatable {
    enum State { case playing, won, lost }

    let columns: Int
    let rows: Int
    let mineCount: Int
    private(set) var mines: Set<Int> = []
    private(set) var opened: Set<Int> = []
    private(set) var flags: Set<Int> = []
    private(set) var state = State.playing

    init(columns: Int, rows: Int, mineCount: Int) {
        self.columns = columns
        self.rows = rows
        self.mineCount = min(mineCount, max(0, columns * rows - 9))
    }

    var count: Int { columns * rows }
    var minesLeft: Int { mineCount - flags.count }

    func neighbors(of cell: Int) -> [Int] {
        let x = cell % columns, y = cell / columns
        var list: [Int] = []
        for dy in -1...1 {
            for dx in -1...1 where dx != 0 || dy != 0 {
                let nx = x + dx, ny = y + dy
                if nx >= 0, nx < columns, ny >= 0, ny < rows { list.append(ny * columns + nx) }
            }
        }
        return list
    }

    func number(at cell: Int) -> Int { neighbors(of: cell).filter(mines.contains).count }

    /// Opens a square. The first one, and those around it, never have a mine.
    mutating func open(_ cell: Int, using generator: inout some RandomNumberGenerator) {
        guard state == .playing, !flags.contains(cell) else { return }
        if mines.isEmpty {
            let safe = Set(neighbors(of: cell) + [cell])
            mines = Set((0..<count).filter { !safe.contains($0) }.shuffled(using: &generator).prefix(mineCount))
        }
        // Tapping an open number opens the rest around it, once enough are
        // flagged.
        if opened.contains(cell) {
            let around = neighbors(of: cell)
            guard number(at: cell) > 0, around.filter(flags.contains).count == number(at: cell) else { return }
            for next in around where !flags.contains(next) && !opened.contains(next) { reveal(next) }
        } else {
            reveal(cell)
        }
        if state == .playing, opened.count == count - mineCount { state = .won }
    }

    private mutating func reveal(_ start: Int) {
        if mines.contains(start) {
            state = .lost
            return
        }
        var waiting = [start]
        while let cell = waiting.popLast() {
            guard !opened.contains(cell), !flags.contains(cell) else { continue }
            opened.insert(cell)
            if number(at: cell) == 0 { waiting += neighbors(of: cell).filter { !opened.contains($0) } }
        }
    }

    mutating func toggleFlag(_ cell: Int) {
        guard state == .playing, !opened.contains(cell) else { return }
        if flags.remove(cell) == nil { flags.insert(cell) }
    }
}
