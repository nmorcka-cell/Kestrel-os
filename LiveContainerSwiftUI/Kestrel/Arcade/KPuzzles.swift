/// Pairs: turn over two cards at a time and find every match.
struct KPairs: Equatable {
    struct Card: Identifiable, Equatable {
        let id: Int
        let symbol: String
        var isUp = false
        var isFound = false
    }

    static let symbols = ["bird.fill", "leaf.fill", "flame.fill", "drop.fill", "bolt.fill", "moon.fill", "star.fill", "heart.fill", "cloud.fill", "snowflake", "fish.fill", "pawprint.fill"]

    private(set) var cards: [Card]
    private(set) var turns = 0

    init(pairs: Int, using generator: inout some RandomNumberGenerator) {
        let picked = Self.symbols.shuffled(using: &generator).prefix(pairs)
        cards = (picked + picked).shuffled(using: &generator).enumerated().map { Card(id: $0.offset, symbol: $0.element) }
    }

    var isWon: Bool { cards.allSatisfy(\.isFound) }
    /// Whether two cards that don't match are still face up.
    var hasMiss: Bool { cards.filter { $0.isUp && !$0.isFound }.count == 2 }

    mutating func flip(_ id: Int) {
        if hasMiss { hideMiss() }
        guard cards.indices.contains(id), !cards[id].isUp, !cards[id].isFound else { return }
        cards[id].isUp = true
        let up = cards.indices.filter { cards[$0].isUp && !cards[$0].isFound }
        guard up.count == 2 else { return }
        turns += 1
        if cards[up[0]].symbol == cards[up[1]].symbol {
            for index in up { cards[index].isFound = true }
        }
    }

    mutating func hideMiss() {
        for index in cards.indices where !cards[index].isFound { cards[index].isUp = false }
    }
}

/// Lights Out: a tap switches a light and the ones beside it. Turn all off.
struct KLightsOut: Equatable {
    let size: Int
    private(set) var isOn: [Bool]
    private(set) var moves = 0

    /// Made from real taps, so it can always be solved.
    init(size: Int = 5, using generator: inout some RandomNumberGenerator) {
        self.size = size
        isOn = Array(repeating: false, count: size * size)
        repeat {
            for cell in isOn.indices where Bool.random(using: &generator) { toggle(cell) }
        } while isWon
    }

    var isWon: Bool { !isOn.contains(true) }

    mutating func tap(_ cell: Int) {
        guard !isWon else { return }
        toggle(cell)
        moves += 1
    }

    private mutating func toggle(_ cell: Int) {
        let x = cell % size, y = cell / size
        isOn[cell].toggle()
        if x > 0 { isOn[cell - 1].toggle() }
        if x < size - 1 { isOn[cell + 1].toggle() }
        if y > 0 { isOn[cell - size].toggle() }
        if y < size - 1 { isOn[cell + size].toggle() }
    }
}

/// Slide: put the numbers in order by sliding them into the gap.
struct KSlide: Equatable {
    let size: Int
    /// 0 is the gap.
    private(set) var tiles: [Int]
    private(set) var moves = 0

    static func solved(_ size: Int) -> [Int] { Array(1..<size * size) + [0] }

    /// Mixed with real slides, so it can always be solved.
    init(size: Int, using generator: inout some RandomNumberGenerator) {
        self.size = size
        tiles = Self.solved(size)
        var last = -1
        repeat {
            for _ in 0..<size * size * 20 {
                let gap = tiles.firstIndex(of: 0) ?? 0
                guard let next = beside(gap).filter({ $0 != last }).randomElement(using: &generator) else { continue }
                tiles.swapAt(gap, next)
                last = gap
            }
        } while isWon
    }

    var isWon: Bool { tiles == Self.solved(size) }

    private func beside(_ cell: Int) -> [Int] {
        let x = cell % size, y = cell / size
        var list: [Int] = []
        if x > 0 { list.append(cell - 1) }
        if x < size - 1 { list.append(cell + 1) }
        if y > 0 { list.append(cell - size) }
        if y < size - 1 { list.append(cell + size) }
        return list
    }

    /// Slides a tile, with any between it and the gap in the same line.
    mutating func tap(_ cell: Int) {
        guard !isWon, let gap = tiles.firstIndex(of: 0), cell != gap else { return }
        let step: Int
        if cell / size == gap / size {
            step = cell < gap ? -1 : 1
        } else if cell % size == gap % size {
            step = cell < gap ? -size : size
        } else {
            return
        }
        var hole = gap
        while hole != cell {
            tiles.swapAt(hole, hole + step)
            hole += step
        }
        moves += 1
    }
}

/// Code Breaker: find four hidden colors. After each guess you learn how many
/// are right, and how many are right but in the wrong place.
struct KCodeBreaker: Equatable {
    struct Guess: Equatable {
        let colors: [Int]
        let right: Int
        let misplaced: Int
    }

    static let colorCount = 6
    static let length = 4
    static let limit = 10
    let code: [Int]
    private(set) var guesses: [Guess] = []

    init(code: [Int]) { self.code = code }
    init(using generator: inout some RandomNumberGenerator) {
        code = (0..<Self.length).map { _ in Int.random(in: 0..<Self.colorCount, using: &generator) }
    }

    var isWon: Bool { guesses.last?.right == Self.length }
    var isLost: Bool { !isWon && guesses.count >= Self.limit }

    mutating func guess(_ colors: [Int]) {
        guard colors.count == Self.length, !isWon, !isLost else { return }
        let right = zip(colors, code).filter { $0 == $1 }.count
        let shared = (0..<Self.colorCount).reduce(0) { sum, color in
            sum + min(colors.filter { $0 == color }.count, code.filter { $0 == color }.count)
        }
        guesses.append(Guess(colors: colors, right: right, misplaced: shared - right))
    }
}
