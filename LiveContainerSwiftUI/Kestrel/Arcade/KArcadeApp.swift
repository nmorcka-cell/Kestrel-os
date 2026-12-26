import SwiftUI

/// The games in Arcade. All made for Kestrel OS.
@available(iOS 26.0, *)
enum KGame: String, CaseIterable, Identifiable {
    case merge, mines, snake, pairs, row, lights, slide, code

    var id: String { rawValue }

    var name: String {
        switch self {
        case .merge: "Merge"
        case .mines: "Minefield"
        case .snake: "Snake"
        case .pairs: "Pairs"
        case .row: "Three in a Row"
        case .lights: "Lights Out"
        case .slide: "Slide"
        case .code: "Code Breaker"
        }
    }

    var hint: String {
        switch self {
        case .merge: "Slide tiles together and double them."
        case .mines: "Open every square without a mine."
        case .snake: "Eat, grow, and don't hit yourself."
        case .pairs: "Find every matching card."
        case .row: "Beat Kestrel, if you can."
        case .lights: "Turn every light off."
        case .slide: "Put the numbers in order."
        case .code: "Find four hidden colors."
        }
    }

    var symbol: String {
        switch self {
        case .merge: "square.stack.3d.up.fill"
        case .mines: "flag.fill"
        case .snake: "scribble.variable"
        case .pairs: "rectangle.on.rectangle.angled.fill"
        case .row: "number"
        case .lights: "lightbulb.fill"
        case .slide: "square.grid.3x3.fill"
        case .code: "lock.open.fill"
        }
    }

    var color: Color {
        switch self {
        case .merge: .orange
        case .mines: .blue
        case .snake: .green
        case .pairs: .pink
        case .row: .purple
        case .lights: .yellow
        case .slide: .teal
        case .code: .indigo
        }
    }

    private var key: String { "app.arcade.best." + rawValue }
    /// The best score, or fewest moves, so far.
    var best: Int? { UserDefaults.standard.object(forKey: key) as? Int }

    /// Keeps a result if it beats the best. True when it does.
    @discardableResult
    func record(_ value: Int, lowerIsBetter: Bool = false) -> Bool {
        if let best, lowerIsBetter ? value >= best : value <= best { return false }
        UserDefaults.standard.set(value, forKey: key)
        return true
    }

    var bestText: String? {
        guard let best else { return nil }
        switch self {
        case .merge, .snake: return "Best \(best.formatted())"
        case .mines: return "Best \(best) seconds"
        case .pairs, .code: return "Best \(best) turns"
        case .row: return best == 1 ? "1 win" : "\(best) wins"
        case .lights, .slide: return "Best \(best) moves"
        }
    }
}

@available(iOS 26.0, *)
struct KArcadeApp: View {
    @Environment(\.kPayload) private var payload
    @State private var path: [KGame] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 16)], spacing: 16) {
                    ForEach(KGame.allCases) { game in
                        NavigationLink(value: game) {
                            HStack(spacing: 14) {
                                KSymbolTile(symbol: game.symbol, color: game.color, size: 58)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(game.name).font(.headline)
                                    Text(game.hint).font(.subheadline).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
                                    Text(game.bestText ?? "Not played yet").font(.caption.weight(.semibold)).foregroundStyle(.tint)
                                }
                                Spacer(minLength: 0)
                            }
                            .multilineTextAlignment(.leading)
                            .kCard()
                        }
                        .buttonStyle(KCardPress())
                    }
                }
                .padding(20)
            }
            .navigationTitle("Arcade")
            .kPage()
            .navigationDestination(for: KGame.self) { game in
                screen(game)
                    .navigationTitle(game.name)
                    .navigationBarTitleDisplayMode(.inline)
                    .kPage()
            }
        }
        .onAppear {
            if let payload, let game = KGame(rawValue: payload) { path = [game] }
        }
    }

    @ViewBuilder private func screen(_ game: KGame) -> some View {
        switch game {
        case .merge: KMergeGame()
        case .mines: KMinefieldGame()
        case .snake: KSnakeGame()
        case .pairs: KPairsGame()
        case .row: KNoughtsGame()
        case .lights: KLightsGame()
        case .slide: KSlideGame()
        case .code: KCodeGame()
        }
    }
}

/// The frame every game shares: numbers on top, the board, and buttons.
@available(iOS 26.0, *)
struct KGameFrame<Board: View, Extra: View>: View {
    let facts: [(name: String, value: String)]
    /// Shown over the board when the game is done.
    var result: String?
    let again: () -> Void
    @ViewBuilder let board: Board
    @ViewBuilder let extra: Extra

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                ForEach(facts, id: \.name) { fact in
                    VStack(spacing: 2) {
                        Text(fact.value).font(.system(.title2, design: .rounded, weight: .bold)).monospacedDigit().contentTransition(.numericText())
                        Text(fact.name).font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .kCard(radius: 18, padding: 10)
                    .accessibilityElement(children: .combine)
                }
            }
            board
                .overlay {
                    if let result {
                        VStack(spacing: 14) {
                            Text(result).font(.title2.bold()).multilineTextAlignment(.center)
                            Button("Play Again", action: again).buttonStyle(.borderedProminent).controlSize(.large)
                        }
                        .padding(26)
                        .background(.regularMaterial, in: .rect(cornerRadius: 28))
                        .shadow(color: .black.opacity(0.2), radius: 20, y: 8)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                .animation(.bouncy, value: result)
            extra
        }
        .frame(maxWidth: 520)
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar { Button("New Game", systemImage: "arrow.counterclockwise", action: again) }
    }
}
