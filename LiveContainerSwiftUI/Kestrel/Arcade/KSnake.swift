/// Snake: eat, grow, and don't hit yourself or the wall.
struct KSnake: Equatable {
    struct Cell: Hashable {
        var x: Int
        var y: Int
    }
    enum Heading { case up, down, left, right
        var opposite: Heading {
            switch self {
            case .up: .down
            case .down: .up
            case .left: .right
            case .right: .left
            }
        }
    }

    let size: Int
    /// The head first.
    private(set) var body: [Cell]
    private(set) var food: Cell
    private(set) var heading = Heading.right
    private(set) var isOver = false
    private(set) var score = 0
    /// Turns waiting, so two quick swipes both count.
    private var turns: [Heading] = []

    init(size: Int = 17, using generator: inout some RandomNumberGenerator) {
        self.size = size
        let middle = size / 2
        body = [Cell(x: middle, y: middle), Cell(x: middle - 1, y: middle), Cell(x: middle - 2, y: middle)]
        food = Cell(x: 0, y: 0)
        placeFood(using: &generator)
    }

    mutating func turn(_ next: Heading) {
        let last = turns.last ?? heading
        guard turns.count < 2, next != last, next != last.opposite else { return }
        turns.append(next)
    }

    mutating func step(using generator: inout some RandomNumberGenerator) {
        guard !isOver else { return }
        if !turns.isEmpty { heading = turns.removeFirst() }
        var head = body[0]
        switch heading {
        case .up: head.y -= 1
        case .down: head.y += 1
        case .left: head.x -= 1
        case .right: head.x += 1
        }
        let eats = head == food
        // The tail moves out of the way, unless the snake grows.
        let solid = eats ? body[...] : body.dropLast()
        guard (0..<size).contains(head.x), (0..<size).contains(head.y), !solid.contains(head) else {
            isOver = true
            return
        }
        body.insert(head, at: 0)
        if eats {
            score += 1
            placeFood(using: &generator)
        } else {
            body.removeLast()
        }
    }

    private mutating func placeFood(using generator: inout some RandomNumberGenerator) {
        let taken = Set(body)
        let free = (0..<size * size).map { Cell(x: $0 % size, y: $0 / size) }.filter { !taken.contains($0) }
        if let place = free.randomElement(using: &generator) { food = place } else { isOver = true }
    }
}
