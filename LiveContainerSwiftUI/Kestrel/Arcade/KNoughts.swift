/// Three in a Row: you against Kestrel, at three levels.
struct KNoughts: Equatable {
    enum Mark: Equatable { case you, kestrel }
    enum Level: Int, CaseIterable, Identifiable {
        case easy, medium, hard
        var id: Int { rawValue }
        var name: String { ["Easy", "Medium", "Hard"][rawValue] }
    }

    private(set) var cells: [Mark?] = Array(repeating: nil, count: 9)

    static let lines = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]

    var winningLine: [Int]? {
        Self.lines.first { line in cells[line[0]] != nil && line.allSatisfy { cells[$0] == cells[line[0]] } }
    }
    var winner: Mark? { winningLine.flatMap { cells[$0[0]] } }
    var open: [Int] { cells.indices.filter { cells[$0] == nil } }
    var isOver: Bool { winner != nil || open.isEmpty }

    mutating func play(_ cell: Int, _ mark: Mark) -> Bool {
        guard !isOver, cells[cell] == nil else { return false }
        cells[cell] = mark
        return true
    }

    /// Kestrel's next square. Hard never loses; easier levels sometimes guess.
    func reply(_ level: Level, using generator: inout some RandomNumberGenerator) -> Int? {
        guard !isOver else { return nil }
        let guesses = level == .easy ? 0.7 : level == .medium ? 0.3 : 0
        if Double.random(in: 0..<1, using: &generator) < guesses { return open.randomElement(using: &generator) }
        let scored = open.map { cell -> (Int, Int) in
            var next = self
            next.cells[cell] = .kestrel
            return (cell, next.value(kestrelsTurn: false, depth: 1))
        }
        let best = scored.map(\.1).max()
        return scored.filter { $0.1 == best }.map(\.0).randomElement(using: &generator)
    }

    private func value(kestrelsTurn: Bool, depth: Int) -> Int {
        if let winner { return winner == .kestrel ? 10 - depth : depth - 10 }
        let choices = open
        if choices.isEmpty { return 0 }
        let values = choices.map { cell -> Int in
            var next = self
            next.cells[cell] = kestrelsTurn ? .kestrel : .you
            return next.value(kestrelsTurn: !kestrelsTurn, depth: depth + 1)
        }
        return (kestrelsTurn ? values.max() : values.min()) ?? 0
    }
}
