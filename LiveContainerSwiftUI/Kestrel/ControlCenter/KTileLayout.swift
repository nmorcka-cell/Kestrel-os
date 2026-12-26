import SwiftUI

/// Packs controls of different sizes into four columns, each in the first
/// place it fits.
struct KTileLayout: Layout {
    var spacing = 12.0
    static let columns = 4

    struct Span: LayoutValueKey {
        static let defaultValue = Size(columns: 1, rows: 1)
    }

    struct Size: Equatable {
        let columns: Int
        let rows: Int
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.width ?? 380
        let cell = cell(width)
        let rows = places(subviews).map { $0.row + $0.size.rows }.max() ?? 0
        return CGSize(width: width, height: rows == 0 ? 0 : Double(rows) * (cell + spacing) - spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let cell = cell(bounds.width)
        for (view, place) in zip(subviews, places(subviews)) {
            let size = ProposedViewSize(width: length(place.size.columns, cell), height: length(place.size.rows, cell))
            view.place(at: CGPoint(x: bounds.minX + Double(place.column) * (cell + spacing),
                                   y: bounds.minY + Double(place.row) * (cell + spacing)),
                       proposal: size)
        }
    }

    private func cell(_ width: Double) -> Double {
        max(1, (width - spacing * Double(Self.columns - 1)) / Double(Self.columns))
    }

    private func length(_ count: Int, _ cell: Double) -> Double {
        Double(count) * cell + Double(count - 1) * spacing
    }

    private func places(_ subviews: Subviews) -> [(column: Int, row: Int, size: Size)] {
        var taken: Set<Int> = []
        return subviews.map { view in
            let size = view[Span.self]
            var spot = 0
            while true {
                let column = spot % Self.columns, row = spot / Self.columns
                let cells = (0..<size.rows).flatMap { r in (0..<size.columns).map { (row + r) * Self.columns + column + $0 } }
                if column + size.columns <= Self.columns && taken.isDisjoint(with: cells) {
                    taken.formUnion(cells)
                    return (column, row, size)
                }
                spot += 1
            }
        }
    }
}
