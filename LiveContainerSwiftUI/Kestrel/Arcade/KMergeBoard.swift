/// Merge: slide the tiles, and two of the same become one of double value.
struct KMergeBoard: Codable, Equatable {
    enum Move: CaseIterable { case up, down, left, right }

    static let size = 4
    private(set) var cells = Array(repeating: 0, count: 16)
    private(set) var score = 0

    init() {}
    init(cells: [Int], score: Int = 0) {
        self.cells = cells
        self.score = score
    }

    static func new(using generator: inout some RandomNumberGenerator) -> KMergeBoard {
        var board = KMergeBoard()
        board.addTile(using: &generator)
        board.addTile(using: &generator)
        return board
    }

    var best: Int { cells.max() ?? 0 }
    var isOver: Bool { !Move.allCases.contains { slid($0) != nil } }

    /// Slides every tile and adds a new one. False when nothing could move.
    mutating func play(_ move: Move, using generator: inout some RandomNumberGenerator) -> Bool {
        guard let next = slid(move) else { return false }
        self = next
        addTile(using: &generator)
        return true
    }

    /// The board after a move, before the new tile, or nil when it's the same.
    func slid(_ move: Move) -> KMergeBoard? {
        var next = self
        for line in Self.lines(move) {
            let (values, gained) = Self.merged(line.map { cells[$0] })
            next.score += gained
            for (place, value) in zip(line, values) { next.cells[place] = value }
        }
        return next.cells == cells ? nil : next
    }

    /// One line pushed to its start. Each tile merges once a move.
    static func merged(_ line: [Int]) -> (values: [Int], gained: Int) {
        var values: [Int] = [], gained = 0, canMerge = false
        for value in line where value > 0 {
            if canMerge, values.last == value {
                values[values.count - 1] = value * 2
                gained += value * 2
                canMerge = false
            } else {
                values.append(value)
                canMerge = true
            }
        }
        return (values + Array(repeating: 0, count: line.count - values.count), gained)
    }

    private static func lines(_ move: Move) -> [[Int]] {
        (0..<size).map { n in
            (0..<size).map { i in
                switch move {
                case .left: n * size + i
                case .right: n * size + size - 1 - i
                case .up: i * size + n
                case .down: (size - 1 - i) * size + n
                }
            }
        }
    }

    private mutating func addTile(using generator: inout some RandomNumberGenerator) {
        guard let place = cells.indices.filter({ cells[$0] == 0 }).randomElement(using: &generator) else { return }
        cells[place] = Int.random(in: 0..<10, using: &generator) == 0 ? 4 : 2
    }
}
