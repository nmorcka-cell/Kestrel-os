// Pixel Pad • 2026-12-31
// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Colors are stored as red, green, blue, alpha. Zero means a transparent cell.
struct PixelGrid: Equatable, Codable {
    let side: Int
    private(set) var cells: [UInt32]

    init(side: Int) {
        precondition((1...64).contains(side))
        self.side = side
        cells = .init(repeating: 0, count: side * side)
    }

    enum CodingKeys: String, CodingKey { case side, cells }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        let n = try box.decode(Int.self, forKey: .side)
        let values = try box.decode([UInt32].self, forKey: .cells)
        guard (1...64).contains(n), values.count == n * n else {
            throw DecodingError.dataCorruptedError(forKey: .cells, in: box, debugDescription: "Invalid grid dimensions")
        }
        side = n
        cells = values
    }

    var blank: Bool { cells.allSatisfy { $0 == 0 } }

    mutating func stroke(from start: Int, to end: Int, color: UInt32, mirror: Bool) {
        guard cells.indices.contains(start), cells.indices.contains(end) else { return }
        let x = start % side, y = start / side
        let dx = end % side - x, dy = end / side - y
        let steps = max(1, max(abs(dx), abs(dy)))
        for s in 0...steps {
            let u = x + Int((Double(s * dx) / Double(steps)).rounded())
            let v = y + Int((Double(s * dy) / Double(steps)).rounded())
            cells[v * side + u] = color
            if mirror { cells[v * side + side - 1 - u] = color }
        }
    }

    mutating func fill(at origin: Int, color: UInt32) {
        guard cells.indices.contains(origin), cells[origin] != color else { return }
        let target = cells[origin]
        var stack = [origin]
        cells[origin] = color
        while let i = stack.popLast() {
            let x = i % side
            for j in [i - side, i + side, x > 0 ? i - 1 : -1, x + 1 < side ? i + 1 : -1] {
                if cells.indices.contains(j) && cells[j] == target {
                    cells[j] = color
                    stack.append(j)
                }
            }
        }
    }

    func rotated() -> Self {
        var result = Self(side: side)
        for i in cells.indices {
            result.cells[(i % side) * side + (side - 1 - i / side)] = cells[i]
        }
        return result
    }
}
