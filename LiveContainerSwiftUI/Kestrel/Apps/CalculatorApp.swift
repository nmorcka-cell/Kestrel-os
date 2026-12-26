import SwiftUI

/// A small math parser for the Calculator, the grapher and Spotlight:
/// + - * / ^ %, brackets, x, pi, e and common functions.
@available(iOS 26.0, *)
enum KMath {
    static func evaluate(_ text: String, x: Double = 0) -> Double? {
        var parser = Parser(text: text.replacingOccurrences(of: "×", with: "*").replacingOccurrences(of: "÷", with: "/").replacingOccurrences(of: "−", with: "-"), x: x)
        guard let value = parser.expression(), parser.atEnd, value.isFinite else { return nil }
        return value
    }

    static func format(_ value: Double) -> String {
        if abs(value) < 1e15, value == value.rounded() { return String(Int64(value)) }
        let f = NumberFormatter()
        f.maximumSignificantDigits = 12
        f.numberStyle = abs(value) >= 1e12 || (abs(value) < 1e-6 && value != 0) ? .scientific : .decimal
        f.usesGroupingSeparator = false
        return f.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private struct Parser {
        let chars: [Character]
        var i = 0
        let x: Double

        init(text: String, x: Double) {
            chars = Array(text.lowercased().filter { !$0.isWhitespace })
            self.x = x
        }

        var atEnd: Bool { i >= chars.count }

        mutating func peek() -> Character? { i < chars.count ? chars[i] : nil }

        mutating func expression() -> Double? {
            guard var value = term() else { return nil }
            while let c = peek(), c == "+" || c == "-" {
                i += 1
                guard let rhs = term() else { return nil }
                value = c == "+" ? value + rhs : value - rhs
            }
            return value
        }

        mutating func term() -> Double? {
            guard var value = power() else { return nil }
            while let c = peek(), c == "*" || c == "/" || c == "(" || c.isLetter {
                if c == "*" || c == "/" { i += 1 }
                guard let rhs = power() else { return nil }
                value = c == "/" ? value / rhs : value * rhs
            }
            return value
        }

        mutating func power() -> Double? {
            guard let base = unary() else { return nil }
            if peek() == "^" {
                i += 1
                guard let exp = power() else { return nil }
                return pow(base, exp)
            }
            return base
        }

        mutating func unary() -> Double? {
            if peek() == "-" { i += 1; return unary().map { -$0 } }
            if peek() == "+" { i += 1; return unary() }
            guard var value = primary() else { return nil }
            while peek() == "%" { i += 1; value /= 100 }
            while peek() == "!" {
                i += 1
                guard value >= 0, value <= 170, value == value.rounded() else { return nil }
                value = (1...max(1, Int(value))).reduce(1.0) { $0 * Double($1) }
            }
            return value
        }

        mutating func primary() -> Double? {
            guard let c = peek() else { return nil }
            if c == "(" {
                i += 1
                let value = expression()
                if peek() == ")" { i += 1 }
                return value
            }
            if c.isNumber || c == "." {
                var s = ""
                while let d = peek(), d.isNumber || d == "." { s.append(d); i += 1 }
                return Double(s)
            }
            if c.isLetter {
                var name = ""
                while let d = peek(), d.isLetter { name.append(d); i += 1 }
                switch name {
                case "x": return x
                case "pi", "π": return .pi
                case "e": return M_E
                default: break
                }
                guard let arg = primary() ?? unaryArg() else { return nil }
                switch name {
                case "sin": return sin(arg)
                case "cos": return cos(arg)
                case "tan": return tan(arg)
                case "sqrt": return sqrt(arg)
                case "log": return log10(arg)
                case "ln": return log(arg)
                case "abs": return abs(arg)
                default: return nil
                }
            }
            if c == "π" { i += 1; return .pi }
            return nil
        }

        mutating func unaryArg() -> Double? { unary() }
    }
}

@available(iOS 26.0, *)
struct KCalculatorApp: View {
    @State private var display = "0"
    @State private var expression = ""
    @State private var history: [String] = []
    @State private var mode = 0
    @State private var graph = "sin(x)*3"
    @State private var range: Double = 10

    var body: some View {
        VStack(spacing: 0) {
            Picker("Mode", selection: $mode) {
                Text("Basic").tag(0)
                Text("Scientific").tag(1)
                Text("Graph").tag(2)
            }
            .pickerStyle(.segmented)
            .padding()
            if mode == 2 {
                grapher
            } else {
                calculator
            }
        }
        .background(Color.black)
        .environment(\.colorScheme, .dark)
    }

    private var calculator: some View {
        VStack(spacing: 12) {
            ScrollView {
                VStack(alignment: .trailing, spacing: 4) {
                    ForEach(history.suffix(6), id: \.self) { line in
                        Text(line).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(maxHeight: 120)
            Text(expression.isEmpty ? " " : expression)
                .font(.title3).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .lineLimit(1)
            Text(display)
                .font(.system(size: 72, weight: .light))
                .minimumScaleFactor(0.3)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .contentTransition(.numericText())
            let rows: [[String]] = mode == 1
                ? [["sin(", "cos(", "tan(", "sqrt(", "^"], ["ln(", "log(", "π", "(", ")"], ["AC", "⌫", "%", "÷", "!"], ["7", "8", "9", "×", "e"], ["4", "5", "6", "−", "x²"], ["1", "2", "3", "+", "1/x"], ["0", ".", "±", "=", ""]]
                : [["AC", "⌫", "%", "÷"], ["7", "8", "9", "×"], ["4", "5", "6", "−"], ["1", "2", "3", "+"], ["±", "0", ".", "="]]
            VStack(spacing: 10) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 10) {
                        ForEach(row, id: \.self) { key in
                            if key.isEmpty {
                                Color.clear.frame(maxWidth: .infinity, maxHeight: 64)
                            } else {
                                Button { press(key) } label: {
                                    Text(key)
                                        .font(.title2.weight(.medium))
                                        .frame(maxWidth: .infinity, maxHeight: 64)
                                }
                                .buttonStyle(.glass)
                                .tint(color(for: key))
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .foregroundStyle(.white)
    }

    private func color(for key: String) -> Color? {
        if ["÷", "×", "−", "+", "="].contains(key) { return .orange }
        if ["AC", "⌫", "%", "±"].contains(key) { return .gray }
        return nil
    }

    private func press(_ key: String) {
        KDevice.tap()
        switch key {
        case "AC": expression = ""; display = "0"
        case "⌫": if !expression.isEmpty { expression.removeLast() }; preview()
        case "=":
            if let value = KMath.evaluate(expression) {
                let answer = KMath.format(value)
                history.append("\(expression) = \(answer)")
                withAnimation { display = answer }
                expression = answer
            } else {
                display = "Error"
            }
        case "±": expression = expression.hasPrefix("-(") ? String(expression.dropFirst(2).dropLast()) : "-(\(expression))"; preview()
        case "x²": expression = "(\(expression))^2"; preview()
        case "1/x": expression = "1/(\(expression))"; preview()
        default: expression += key; preview()
        }
    }

    private func preview() {
        if let value = KMath.evaluate(expression) {
            withAnimation { display = KMath.format(value) }
        }
    }

    private var grapher: some View {
        VStack(spacing: 12) {
            HStack {
                Text("y =").font(.title3.monospaced())
                TextField("Equation, like x^2 - 3", text: $graph)
                    .font(.title3.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding()
            .kestrelGlass(Capsule())
            HStack {
                Text("Range ±\(Int(range))")
                Slider(value: $range, in: 1...100)
            }
            Canvas { context, size in
                let mid = CGPoint(x: size.width / 2, y: size.height / 2)
                let scale = size.width / (range * 2)
                var axes = Path()
                axes.move(to: CGPoint(x: 0, y: mid.y)); axes.addLine(to: CGPoint(x: size.width, y: mid.y))
                axes.move(to: CGPoint(x: mid.x, y: 0)); axes.addLine(to: CGPoint(x: mid.x, y: size.height))
                context.stroke(axes, with: .color(.white.opacity(0.4)), lineWidth: 1)
                var grid = Path()
                let step = range > 20 ? 10.0 : 1.0
                var gx = -range
                while gx <= range {
                    let px = mid.x + gx * scale
                    grid.move(to: CGPoint(x: px, y: 0)); grid.addLine(to: CGPoint(x: px, y: size.height))
                    gx += step
                }
                context.stroke(grid, with: .color(.white.opacity(0.08)), lineWidth: 1)
                var curve = Path()
                var started = false
                for px in stride(from: 0.0, through: size.width, by: 1) {
                    let xv = (px - mid.x) / scale
                    guard let yv = KMath.evaluate(graph, x: xv), abs(yv) < range * 10 else { started = false; continue }
                    let point = CGPoint(x: px, y: mid.y - yv * scale)
                    if started { curve.addLine(to: point) } else { curve.move(to: point); started = true }
                }
                context.stroke(curve, with: .color(.orange), lineWidth: 2.5)
            }
            .background(Color.white.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .padding()
        .foregroundStyle(.white)
    }
}
