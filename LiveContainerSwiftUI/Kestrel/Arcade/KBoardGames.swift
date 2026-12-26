import SwiftUI

@available(iOS 26.0, *)
struct KPairsGame: View {
    @AppStorage("app.arcade.pairs.count") private var count = 8
    @State private var game = KPairsGame.fresh(8)
    @State private var hiding: Task<Void, Never>?

    private static func fresh(_ count: Int) -> KPairs {
        var generator = SystemRandomNumberGenerator()
        return KPairs(pairs: count, using: &generator)
    }

    var body: some View {
        KGameFrame(facts: [("Turns", "\(game.turns)"), ("Best with 8", KGame.pairs.best.map(String.init) ?? "–")],
                   result: game.isWon ? "Done in \(game.turns) Turns" : nil, again: restart) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(game.cards) { card in
                    let shows = card.isUp || card.isFound
                    Button { flip(card) } label: {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(shows ? AnyShapeStyle(.white) : AnyShapeStyle(.tint))
                            .overlay {
                                Image(systemName: shows ? card.symbol : "bird")
                                    .font(.title)
                                    .foregroundStyle(shows ? AnyShapeStyle(.pink) : AnyShapeStyle(.white.opacity(0.5)))
                            }
                            .aspectRatio(0.86, contentMode: .fit)
                            .opacity(card.isFound ? 0.55 : 1)
                            .rotation3DEffect(.degrees(shows ? 0 : 180), axis: (0, 1, 0))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(shows ? card.symbol.replacingOccurrences(of: ".fill", with: "") : "Card \(card.id + 1)")
                }
            }
        } extra: {
            Picker("Pairs", selection: $count) {
                Text("6 Pairs").tag(6)
                Text("8 Pairs").tag(8)
                Text("12 Pairs").tag(12)
            }
            .pickerStyle(.segmented)
        }
        .onAppear { if game.cards.count != count * 2 { restart() } }
        .onChange(of: count) { restart() }
    }

    private func flip(_ card: KPairs.Card) {
        hiding?.cancel()
        KDevice.tap()
        withAnimation(.snappy) { game.flip(card.id) }
        if game.isWon {
            if count == 8 { KGame.pairs.record(game.turns, lowerIsBetter: true) }
        } else if game.hasMiss {
            hiding = Task {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                withAnimation(.snappy) { game.hideMiss() }
            }
        }
    }

    private func restart() {
        hiding?.cancel()
        withAnimation(.snappy) { game = Self.fresh(count) }
    }
}

@available(iOS 26.0, *)
struct KNoughtsGame: View {
    @AppStorage("app.arcade.row.level") private var level = 1
    @State private var game = KNoughts()
    @State private var isThinking = false
    @State private var kestrelStarts = false

    var body: some View {
        KGameFrame(facts: [("Your Wins", "\(KGame.row.best ?? 0)")], result: result, again: { restart() }) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(0..<9) { cell in
                    let mark = game.cells[cell]
                    Button { play(cell) } label: {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(game.winningLine?.contains(cell) == true ? AnyShapeStyle(.tint.opacity(0.35)) : AnyShapeStyle(.primary.opacity(0.07)))
                            .aspectRatio(1, contentMode: .fit)
                            .overlay {
                                if let mark {
                                    Image(systemName: mark == .you ? "xmark" : "circle")
                                        .font(.system(size: 52, weight: .bold))
                                        .foregroundStyle(mark == .you ? .blue : .orange)
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                    }
                    .buttonStyle(KCardPress())
                    .accessibilityLabel(mark == nil ? "Empty square \(cell + 1)" : mark == .you ? "Yours" : "Kestrel's")
                }
            }
            .kCard(radius: 30, padding: 12)
        } extra: {
            Picker("Level", selection: $level) { ForEach(KNoughts.Level.allCases) { Text($0.name).tag($0.rawValue) } }
                .pickerStyle(.segmented)
        }
        .onChange(of: level) { restart() }
    }

    private var result: String? {
        guard game.isOver else { return nil }
        return switch game.winner {
        case .you: "You Win!"
        case .kestrel: "Kestrel Wins"
        case nil: "A Draw"
        }
    }

    private func play(_ cell: Int) {
        guard !isThinking else { return }
        var next = game
        guard next.play(cell, .you) else { return }
        KDevice.tap()
        withAnimation(.snappy) { game = next }
        if game.winner == .you { KGame.row.record((KGame.row.best ?? 0) + 1) }
        if !game.isOver { reply() }
    }

    private func reply() {
        isThinking = true
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            var generator = SystemRandomNumberGenerator()
            if let cell = game.reply(KNoughts.Level(rawValue: level) ?? .medium, using: &generator) {
                withAnimation(.snappy) { _ = game.play(cell, .kestrel) }
            }
            isThinking = false
        }
    }

    /// Each new game, the other one starts.
    private func restart() {
        guard !isThinking else { return }
        withAnimation(.snappy) { game = KNoughts() }
        kestrelStarts.toggle()
        if kestrelStarts { reply() }
    }
}

@available(iOS 26.0, *)
struct KLightsGame: View {
    @State private var game = KLightsGame.fresh()

    private static func fresh() -> KLightsOut {
        var generator = SystemRandomNumberGenerator()
        return KLightsOut(using: &generator)
    }

    var body: some View {
        KGameFrame(facts: [("Moves", "\(game.moves)"), ("Lights On", "\(game.isOn.filter { $0 }.count)"), ("Best", KGame.lights.best.map(String.init) ?? "–")],
                   result: game.isWon ? "All Off in \(game.moves) Moves" : nil, again: { withAnimation { game = Self.fresh() } }) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: game.size), spacing: 10) {
                ForEach(game.isOn.indices, id: \.self) { cell in
                    let isOn = game.isOn[cell]
                    Button {
                        KDevice.tap()
                        withAnimation(.snappy(duration: 0.2)) { game.tap(cell) }
                        if game.isWon { KGame.lights.record(game.moves, lowerIsBetter: true) }
                    } label: {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isOn ? AnyShapeStyle(Color.yellow.gradient) : AnyShapeStyle(.primary.opacity(0.12)))
                            .shadow(color: .yellow.opacity(isOn ? 0.6 : 0), radius: 10)
                            .aspectRatio(1, contentMode: .fit)
                    }
                    .buttonStyle(KCardPress())
                    .accessibilityLabel("Light \(cell + 1)")
                    .accessibilityValue(isOn ? "On" : "Off")
                }
            }
            .kCard(radius: 28, padding: 12)
        } extra: {
            Text("A tap also switches the lights beside it.").font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

@available(iOS 26.0, *)
struct KSlideGame: View {
    @AppStorage("app.arcade.slide.size") private var size = 4
    @State private var game = KSlideGame.fresh(4)

    private static func fresh(_ size: Int) -> KSlide {
        var generator = SystemRandomNumberGenerator()
        return KSlide(size: size, using: &generator)
    }

    var body: some View {
        KGameFrame(facts: [("Moves", "\(game.moves)"), ("Best 4 × 4", KGame.slide.best.map(String.init) ?? "–")],
                   result: game.isWon ? "Solved in \(game.moves) Moves" : nil, again: restart) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: game.size), spacing: 8) {
                ForEach(Array(game.tiles.enumerated()), id: \.element) { cell, tile in
                    Button {
                        KDevice.tap()
                        withAnimation(.snappy(duration: 0.18)) { game.tap(cell) }
                        if game.isWon && size == 4 { KGame.slide.record(game.moves, lowerIsBetter: true) }
                    } label: {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(.tint)
                            .overlay { Text("\(tile)").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(.white) }
                            .aspectRatio(1, contentMode: .fit)
                            .opacity(tile == 0 ? 0 : 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(tile == 0)
                    .accessibilityHidden(tile == 0)
                }
            }
            .kCard(radius: 28, padding: 12)
        } extra: {
            Picker("Size", selection: $size) {
                Text("3 × 3").tag(3)
                Text("4 × 4").tag(4)
                Text("5 × 5").tag(5)
            }
            .pickerStyle(.segmented)
        }
        .onAppear { if game.size != size { restart() } }
        .onChange(of: size) { restart() }
    }

    private func restart() { withAnimation(.snappy) { game = Self.fresh(min(max(size, 3), 5)) } }
}

@available(iOS 26.0, *)
struct KCodeGame: View {
    private static let colors: [(name: String, color: Color)] = [("Red", .red), ("Orange", .orange), ("Yellow", .yellow), ("Green", .green), ("Blue", .blue), ("Purple", .purple)]
    @State private var game = KCodeGame.fresh()
    @State private var row: [Int] = []

    private static func fresh() -> KCodeBreaker {
        var generator = SystemRandomNumberGenerator()
        return KCodeBreaker(using: &generator)
    }

    var body: some View {
        KGameFrame(facts: [("Guesses Left", "\(KCodeBreaker.limit - game.guesses.count)"), ("Best", KGame.code.best.map(String.init) ?? "–")],
                   result: game.isWon ? "Cracked in \(game.guesses.count)" : nil, again: restart) {
            ScrollView {
                VStack(spacing: 10) {
                    if game.isLost {
                        HStack {
                            Text("The code was").foregroundStyle(.secondary)
                            pegs(game.code)
                        }
                    }
                    ForEach(Array(game.guesses.enumerated()).reversed(), id: \.offset) { index, guess in
                        HStack {
                            Text("\(index + 1)").font(.headline).foregroundStyle(.secondary).frame(width: 26)
                            pegs(guess.colors)
                            Spacer()
                            Label("\(guess.right)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                            Label("\(guess.misplaced)", systemImage: "arrow.left.arrow.right.circle.fill").foregroundStyle(.orange)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if game.guesses.isEmpty { Text("Pick four colors below. Green counts the right ones, orange the right colors in the wrong place.").foregroundStyle(.secondary).multilineTextAlignment(.center) }
                }
                .frame(maxWidth: .infinity)
            }
            .frame(minHeight: 220)
            .kCard(radius: 28)
        } extra: {
            VStack(spacing: 14) {
                HStack {
                    pegs(row + Array(repeating: -1, count: KCodeBreaker.length - row.count))
                    Button("Delete", systemImage: "delete.left") { _ = row.popLast() }.labelStyle(.iconOnly).disabled(row.isEmpty)
                    Spacer()
                    Button("Guess", action: guess).buttonStyle(.borderedProminent).disabled(row.count < KCodeBreaker.length)
                }
                HStack {
                    ForEach(Self.colors.indices, id: \.self) { index in
                        Button { if row.count < KCodeBreaker.length { row.append(index) } } label: {
                            Circle().fill(Self.colors[index].color.gradient).frame(width: 44, height: 44)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel(Self.colors[index].name)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .disabled(game.isWon || game.isLost)
        }
    }

    private func pegs(_ colors: [Int]) -> some View {
        HStack(spacing: 7) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, index in
                Circle()
                    .fill(index < 0 ? AnyShapeStyle(.primary.opacity(0.12)) : AnyShapeStyle(Self.colors[index].color.gradient))
                    .frame(width: 30, height: 30)
                    .accessibilityLabel(index < 0 ? "Empty" : Self.colors[index].name)
            }
        }
    }

    private func guess() {
        KDevice.tap(.medium)
        withAnimation(.snappy) { game.guess(row) }
        row = []
        if game.isWon { KGame.code.record(game.guesses.count, lowerIsBetter: true) }
    }

    private func restart() {
        row = []
        withAnimation(.snappy) { game = Self.fresh() }
    }
}
