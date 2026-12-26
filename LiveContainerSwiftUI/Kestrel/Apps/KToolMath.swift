import Foundation

/// The sums behind some Toolbox tools.
enum KToolMath {
    /// 1 to 3999 as Roman numerals.
    static func roman(_ number: Int) -> String? {
        guard (1...3999).contains(number) else { return nil }
        var left = number, text = ""
        for (value, sign) in [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"), (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] {
            while left >= value {
                text += sign
                left -= value
            }
        }
        return text
    }

    /// Roman numerals as a number, or nil when they aren't written right.
    static func number(roman text: String) -> Int? {
        let values: [Character: Int] = ["I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000]
        let digits = text.uppercased().compactMap { values[$0] }
        guard !digits.isEmpty, digits.count == text.count else { return nil }
        var total = 0
        for (index, value) in digits.enumerated() {
            total += index + 1 < digits.count && value < digits[index + 1] ? -value : value
        }
        return roman(total) == text.uppercased() ? total : nil
    }

    /// The smallest whole ratio, like 16 and 9 for 1920 and 1080.
    static func ratio(_ width: Int, _ height: Int) -> (Int, Int)? {
        guard width > 0, height > 0 else { return nil }
        var a = width, b = height
        while b != 0 { (a, b) = (b, a % b) }
        return (width / a, height / a)
    }

    /// Beats a minute from the times of taps. Nil until there are two.
    static func tempo(_ taps: [TimeInterval]) -> Int? {
        guard let first = taps.first, let last = taps.last, taps.count > 1, last > first else { return nil }
        return min(300, max(20, Int((60 * Double(taps.count - 1) / (last - first)).rounded())))
    }

    /// Taps that belong together: a pause of over two seconds starts again.
    static func adding(_ tap: TimeInterval, to taps: [TimeInterval]) -> [TimeInterval] {
        guard let last = taps.last, tap - last < 2 else { return [tap] }
        return Array((taps + [tap]).suffix(8))
    }
}

/// A breathing pattern: seconds for each part.
struct KBreath: Hashable, Identifiable {
    struct Step: Hashable {
        let name: String
        let seconds: Double
        /// How big the circle is when the part ends, from 0 to 1.
        let end: Double
    }

    let name: String
    let steps: [Step]
    var id: String { name }

    static let all = [
        KBreath(name: "Calm", steps: [Step(name: "Breathe In", seconds: 4, end: 1), Step(name: "Breathe Out", seconds: 6, end: 0)]),
        KBreath(name: "Box", steps: [Step(name: "Breathe In", seconds: 4, end: 1), Step(name: "Hold", seconds: 4, end: 1), Step(name: "Breathe Out", seconds: 4, end: 0), Step(name: "Hold", seconds: 4, end: 0)]),
        KBreath(name: "Even", steps: [Step(name: "Breathe In", seconds: 5, end: 1), Step(name: "Breathe Out", seconds: 5, end: 0)])
    ]

    var length: Double { steps.reduce(0) { $0 + $1.seconds } }

    /// What to do at a time since the start, and how big the circle is.
    func now(_ time: TimeInterval) -> (name: String, left: Int, size: Double) {
        var rest = max(0, time).truncatingRemainder(dividingBy: length)
        var size = steps.last?.end ?? 0
        for step in steps {
            if rest < step.seconds {
                let part = rest / step.seconds
                let eased = part * part * (3 - 2 * part)
                return (step.name, Int((step.seconds - rest).rounded(.up)), size + (step.end - size) * eased)
            }
            rest -= step.seconds
            size = step.end
        }
        return (steps[0].name, 0, size)
    }
}

/// Sounds made from numbers, for the metronome and Sleep Sounds.
enum KSoundMaker {
    static let rate = 44_100.0

    enum Noise: String, CaseIterable, Identifiable {
        case white = "White Noise", pink = "Pink Noise", brown = "Brown Noise", ocean = "Ocean Waves", fan = "Fan"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .white: "waveform"
            case .pink: "leaf.fill"
            case .brown: "mountain.2.fill"
            case .ocean: "water.waves"
            case .fan: "fan.fill"
            }
        }
    }

    /// One bar of clicks, the first a little higher.
    static func bar(tempo: Int, beats: Int) -> [Float] {
        let beat = Int(rate * 60 / Double(max(20, tempo)))
        var samples = [Float](repeating: 0, count: beat * max(1, beats))
        for index in 0..<max(1, beats) {
            let pitch = index == 0 && beats > 1 ? 1600.0 : 1050.0
            for n in 0..<min(1800, beat) {
                let time = Double(n) / rate
                samples[index * beat + n] = Float(sin(2 * .pi * pitch * time) * exp(-time * 110) * 0.8)
            }
        }
        return samples
    }

    /// Noise that loops without a click: its end fades into its start.
    static func noise(_ kind: Noise, seconds: Double, using generator: inout some RandomNumberGenerator) -> [Float] {
        let count = Int(rate * seconds), fade = min(count / 2, Int(rate))
        var raw = [Double](repeating: 0, count: count + fade)
        var a = 0.0, b = 0.0, c = 0.0, low = 0.0
        for n in raw.indices {
            let white = Double.random(in: -1...1, using: &generator)
            switch kind {
            case .white: raw[n] = white * 0.35
            case .pink:
                a = 0.99765 * a + white * 0.0990460
                b = 0.96300 * b + white * 0.2965164
                c = 0.57000 * c + white * 1.0526913
                raw[n] = (a + b + c + white * 0.1848) * 0.11
            case .brown, .ocean, .fan:
                low = (low + 0.02 * white) / 1.02
                raw[n] = low * 3
            }
            if kind == .fan { raw[n] = raw[n] * 0.7 + white * 0.04 }
        }
        if kind == .ocean {
            // Two whole waves a loop, so the swell joins up too.
            for n in raw.indices { raw[n] *= 0.35 + 0.65 * pow(0.5 - 0.5 * cos(2 * .pi * 2 * Double(n) / Double(count)), 1.5) }
        }
        return (0..<count).map { n in
            guard n < fade else { return Float(min(1, max(-1, raw[n]))) }
            let part = Double(n) / Double(fade)
            return Float(min(1, max(-1, raw[n] * part.squareRoot() + raw[count + n] * (1 - part).squareRoot())))
        }
    }
}
