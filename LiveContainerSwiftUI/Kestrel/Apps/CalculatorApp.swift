import SwiftUI

@available(iOS 26.0, *)
struct CalculatorApp: View {
    @State private var display = "0"
    @State private var stored: Double? = nil
    @State private var pending: Operation? = nil
    @State private var typing = false
    @AppStorage(SettingsKey.accent) private var accent = 0

    enum Operation {
        case add, subtract, multiply, divide

        func apply(_ a: Double, _ b: Double) -> Double {
            switch self {
            case .add: return a + b
            case .subtract: return a - b
            case .multiply: return a * b
            case .divide: return b == 0 ? .nan : a / b
            }
        }
    }

    private let rows: [[String]] = [
        ["AC", "±", "%", "÷"],
        ["7", "8", "9", "×"],
        ["4", "5", "6", "−"],
        ["1", "2", "3", "+"],
        ["0", ".", "="]
    ]

    var body: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 12
            let width = min(geo.size.width, 460) - 40
            let key = (width - spacing * 3) / 4
            VStack(spacing: spacing) {
                Spacer()
                Text(display)
                    .font(.system(size: 76, weight: .light, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, 8)
                    .textSelection(.enabled)
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: spacing) {
                        ForEach(row, id: \.self) { label in
                            Button {
                                press(label)
                            } label: {
                                Text(label)
                                    .font(.system(size: key * 0.38, weight: .medium, design: .rounded))
                                    .frame(width: label == "0" ? key * 2 + spacing : key, height: key)
                                    .foregroundStyle(textColor(for: label))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .kestrelGlass(Capsule(), tint: glassTint(for: label), interactive: true)
                        }
                    }
                }
            }
            .frame(width: width)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func color(for label: String) -> Color {
        if ["÷", "×", "−", "+", "="].contains(label) {
            if let op = operation(for: label), op == pending, !typing {
                return Color.white
            }
            return Theme.accent(accent)
        }
        if ["AC", "±", "%"].contains(label) { return Color(.systemGray3) }
        return Color(.secondarySystemBackground)
    }

    /// Number keys are plain glass; the rest are tinted glass.
    private func glassTint(for label: String) -> Color? {
        if ["÷", "×", "−", "+", "=", "AC", "±", "%"].contains(label) {
            return color(for: label)
        }
        return nil
    }

    private func textColor(for label: String) -> Color {
        if ["÷", "×", "−", "+", "="].contains(label) {
            if let op = operation(for: label), op == pending, !typing {
                return Theme.accent(accent)
            }
            return .white
        }
        return .primary
    }

    private func operation(for label: String) -> Operation? {
        switch label {
        case "+": return .add
        case "−": return .subtract
        case "×": return .multiply
        case "÷": return .divide
        default: return nil
        }
    }

    private func press(_ label: String) {
        switch label {
        case "0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
            if !typing || display == "0" {
                display = label
                typing = true
            } else if display.count < 14 {
                display += label
            }
        case ".":
            if !typing {
                display = "0."
                typing = true
            } else if !display.contains(".") {
                display += "."
            }
        case "AC":
            display = "0"
            stored = nil
            pending = nil
            typing = false
        case "±":
            if display != "0" && display != "Error" {
                if display.hasPrefix("-") {
                    display.removeFirst()
                } else {
                    display = "-" + display
                }
            }
        case "%":
            display = format((Double(display) ?? 0) / 100)
            typing = false
        case "=":
            if let op = pending, let left = stored {
                display = format(op.apply(left, Double(display) ?? 0))
                stored = nil
                pending = nil
                typing = false
            }
        default:
            guard let op = operation(for: label) else { return }
            let current = Double(display) ?? 0
            if let previous = pending, let left = stored, typing {
                let result = previous.apply(left, current)
                display = format(result)
                stored = result
            } else {
                stored = current
            }
            pending = op
            typing = false
        }
    }

    private func format(_ value: Double) -> String {
        if value.isNaN || value.isInfinite { return "Error" }
        if value == value.rounded() && abs(value) < 1e15 {
            return String(Int64(value))
        }
        return String(format: "%.10g", value)
    }
}
