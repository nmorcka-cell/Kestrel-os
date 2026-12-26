import AVFoundation
import SwiftUI

// More Toolbox tools, from Kestrel OS 5.0.

@available(iOS 26.0, *)
struct KMetronomeTool: View {
    @ObservedObject private var player = KLoopPlayer.shared
    @AppStorage("tool.metronome.tempo") private var tempo = 100
    @AppStorage("tool.metronome.beats") private var beats = 4
    @State private var taps: [TimeInterval] = []

    private var isOn: Bool { player.playing == "metronome" }

    var body: some View {
        Form {
            Section {
                VStack(spacing: 14) {
                    Text("\(tempo)").font(.system(size: 88, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText())
                    Text("beats a minute").foregroundStyle(.secondary)
                    Slider(value: Binding(get: { Double(tempo) }, set: { tempo = Int($0) }), in: 30...240, step: 1) { editing in
                        if !editing { restart() }
                    }
                    .accessibilityLabel("Tempo")
                    HStack(spacing: 16) {
                        Button("Tap the Beat") {
                            taps = KToolMath.adding(Date.now.timeIntervalSinceReferenceDate, to: taps)
                            if let found = KToolMath.tempo(taps) {
                                withAnimation(.snappy) { tempo = min(240, max(30, found)) }
                                restart()
                            }
                        }
                        .buttonStyle(.bordered)
                        Button(isOn ? "Stop" : "Start") { isOn ? player.stop() : start() }.buttonStyle(.borderedProminent)
                    }
                    .controlSize(.large)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            Picker("Beats in a Bar", selection: $beats) { ForEach(1..<9) { Text("\($0)").tag($0) } }
                .onChange(of: beats) { restart() }
        }
    }

    private func start() { player.play("metronome", samples: KSoundMaker.bar(tempo: tempo, beats: beats)) }
    private func restart() { if isOn { start() } }
}

@available(iOS 26.0, *)
struct KSleepSoundsTool: View {
    @ObservedObject private var player = KLoopPlayer.shared
    @State private var minutes = 0
    @State private var making: String?

    var body: some View {
        Form {
            Section {
                ForEach(KSoundMaker.Noise.allCases) { noise in
                    let isOn = player.playing == noise.rawValue
                    Button { isOn ? player.stop() : start(noise) } label: {
                        HStack(spacing: 14) {
                            KSymbolTile(symbol: noise.symbol, color: .indigo, size: 40)
                            Text(noise.rawValue).font(.headline)
                            Spacer()
                            if making == noise.rawValue { ProgressView() } else {
                                Image(systemName: isOn ? "stop.circle.fill" : "play.circle.fill").font(.title).foregroundStyle(.tint).contentTransition(.symbolEffect(.replace))
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(making != nil)
                }
            } footer: {
                Text("Made on your device, so they work without internet. They keep playing when you close Toolbox.")
            }
            Section {
                LabeledContent("Volume") { Slider(value: $player.volume, in: 0...1).frame(maxWidth: 260) }
                Picker("Stop After", selection: $minutes) {
                    Text("Never").tag(0)
                    ForEach([10, 20, 30, 45, 60, 90], id: \.self) { Text("\($0) minutes").tag($0) }
                }
                .onChange(of: minutes) { if player.playing != nil { player.stop(after: minutes == 0 ? nil : minutes) } }
                if let end = player.stopsAt { LabeledContent("Stops At", value: end.formatted(date: .omitted, time: .shortened)) }
            }
        }
    }

    private func start(_ noise: KSoundMaker.Noise) {
        making = noise.rawValue
        Task {
            let samples = await Task.detached(priority: .userInitiated) {
                var generator = SystemRandomNumberGenerator()
                return KSoundMaker.noise(noise, seconds: 16, using: &generator)
            }.value
            making = nil
            player.play(noise.rawValue, samples: samples)
            player.stop(after: minutes == 0 ? nil : minutes)
        }
    }
}

@available(iOS 26.0, *)
struct KBreathingTool: View {
    @State private var pattern = KBreath.all[0]
    @State private var start: Date?

    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            TimelineView(.animation(paused: start == nil)) { context in
                let now = pattern.now(start.map { context.date.timeIntervalSince($0) } ?? 0)
                ZStack {
                    Circle().fill(.tint.opacity(0.15)).frame(width: 290, height: 290)
                    Circle().fill(.tint.opacity(0.5)).frame(width: 290, height: 290).scaleEffect(0.35 + 0.65 * (start == nil ? 0.3 : now.size))
                    VStack(spacing: 4) {
                        Text(start == nil ? "Ready" : now.name).font(.title2.bold())
                        if start != nil { Text("\(now.left)").font(.system(.largeTitle, design: .rounded, weight: .semibold)).monospacedDigit() }
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Button(start == nil ? "Start" : "Stop") { withAnimation { start = start == nil ? .now : nil } }
                .buttonStyle(.borderedProminent)
                .controlSize(.extraLarge)
            Picker("Pattern", selection: $pattern) { ForEach(KBreath.all) { Text($0.name).tag($0) } }
                .pickerStyle(.segmented)
                .frame(maxWidth: 360)
                .onChange(of: pattern) { if start != nil { start = .now } }
            Text("Stop if you feel dizzy, and breathe normally.").font(.footnote).foregroundStyle(.secondary)
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity)
    }
}

/// Listens to how loud it is. Nothing is saved.
@available(iOS 26.0, *)
@MainActor
final class KSoundMeter: ObservableObject {
    @Published private(set) var level = 0.0
    @Published private(set) var peak = 0.0
    @Published private(set) var isOn = false
    @Published private(set) var isDenied = false
    private var recorder: AVAudioRecorder?
    private var listening: Task<Void, Never>?

    func start() {
        AVAudioApplication.requestRecordPermission { ok in
            Task { @MainActor in
                self.isDenied = !ok
                if ok { self.listen() }
            }
        }
    }

    private func listen() {
        guard !KRecorder.shared.recording, !isOn else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .measurement, options: [.mixWithOthers, .defaultToSpeaker])
        try? session.setActive(true)
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatAppleLossless, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1]
        guard let recorder = try? AVAudioRecorder(url: URL(fileURLWithPath: "/dev/null"), settings: settings) else { return }
        recorder.isMeteringEnabled = true
        recorder.record()
        self.recorder = recorder
        isOn = true
        peak = 0
        listening = Task {
            while !Task.isCancelled {
                recorder.updateMeters()
                // -60 is a quiet room for the microphone, 0 the loudest.
                let now = Double(max(0, recorder.averagePower(forChannel: 0) + 60) / 60)
                level += (now - level) * 0.4
                peak = max(peak, now)
                try? await Task.sleep(for: .milliseconds(60))
            }
        }
    }

    func stop() {
        listening?.cancel()
        recorder?.stop()
        recorder = nil
        isOn = false
        level = 0
        KAudio.configure()
    }
}

@available(iOS 26.0, *)
struct KSoundMeterTool: View {
    @StateObject private var meter = KSoundMeter()

    private var word: String {
        switch meter.level {
        case ..<0.3: "Quiet"
        case ..<0.55: "Normal"
        case ..<0.8: "Loud"
        default: "Very Loud"
        }
    }

    var body: some View {
        VStack(spacing: 26) {
            Gauge(value: meter.level) { Text("Loudness") } currentValueLabel: { Text("\(Int(meter.level * 100))") }
                .gaugeStyle(.accessoryCircular)
                .tint(Gradient(colors: [.green, .yellow, .red]))
                .scaleEffect(3.4)
                .frame(width: 240, height: 240)
            Text(meter.isOn ? word : "Off").font(.title.bold())
            if meter.isOn { Text("Loudest so far: \(Int(meter.peak * 100))").foregroundStyle(.secondary).monospacedDigit() }
            Button(meter.isOn ? "Stop" : "Start") { meter.isOn ? meter.stop() : meter.start() }.buttonStyle(.borderedProminent).controlSize(.large)
            Text(meter.isDenied ? "Kestrel OS can't use the microphone. Allow it in the Settings app on your iPad." : "From 0 to 100 on this microphone. These aren't real decibels, and nothing is recorded.")
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDisappear { if meter.isOn { meter.stop() } }
    }
}

@available(iOS 26.0, *)
struct KScoreboardTool: View {
    @AppStorage("tool.score.a") private var a = 0
    @AppStorage("tool.score.b") private var b = 0
    @AppStorage("tool.score.nameA") private var nameA = "Home"
    @AppStorage("tool.score.nameB") private var nameB = "Guests"

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                side($nameA, $a, .blue)
                side($nameB, $b, .red)
            }
            HStack {
                Button("Swap Sides", systemImage: "arrow.left.arrow.right") {
                    withAnimation { (a, b, nameA, nameB) = (b, a, nameB, nameA) }
                }
                Spacer()
                Button("Reset", role: .destructive) { withAnimation { (a, b) = (0, 0) } }
            }
            .buttonStyle(.bordered)
        }
        .padding(20)
    }

    private func side(_ name: Binding<String>, _ score: Binding<Int>, _ color: Color) -> some View {
        VStack(spacing: 8) {
            TextField("Team", text: name).font(.title2.bold()).multilineTextAlignment(.center)
            Button {
                KDevice.tap()
                withAnimation(.snappy) { score.wrappedValue += 1 }
            } label: {
                Text("\(score.wrappedValue)")
                    .font(.system(size: 130, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.3)
                    .lineLimit(1)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(score.wrappedValue)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(KCardPress())
            .accessibilityLabel("\(name.wrappedValue), \(score.wrappedValue). Add a point")
            Button("Take One Away", systemImage: "minus.circle.fill") { withAnimation(.snappy) { score.wrappedValue = max(0, score.wrappedValue - 1) } }
                .labelStyle(.iconOnly)
                .font(.title)
                .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
        .padding(18)
        .background(color.gradient, in: .rect(cornerRadius: 30))
    }
}

@available(iOS 26.0, *)
struct KPickerWheelTool: View {
    @AppStorage("tool.wheel.names") private var text = "Pizza\nTacos\nPasta\nSushi"
    @State private var angle = 0.0
    @State private var winner: String?
    @State private var isSpinning = false

    private var names: [String] {
        Array(text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.prefix(24))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                let names = names
                ZStack(alignment: .top) {
                    Canvas { drawing, size in
                        let middle = CGPoint(x: size.width / 2, y: size.height / 2), radius = min(size.width, size.height) / 2
                        let slice = 360 / Double(max(1, names.count))
                        for (index, name) in names.enumerated() {
                            // The first slice is centered at the top.
                            let from = Double(index) * slice - 90 - slice / 2
                            var path = Path()
                            path.move(to: middle)
                            path.addArc(center: middle, radius: radius, startAngle: .degrees(from), endAngle: .degrees(from + slice), clockwise: false)
                            path.closeSubpath()
                            drawing.fill(path, with: .color(Color(hue: Double(index) / Double(names.count), saturation: 0.62, brightness: 0.86)))
                            var label = drawing
                            label.translateBy(x: middle.x, y: middle.y)
                            label.rotate(by: .degrees(from + slice / 2))
                            label.draw(Text(name).font(.system(size: names.count > 12 ? 13 : 17, weight: .bold)).foregroundStyle(.white), at: CGPoint(x: radius * 0.62, y: 0))
                        }
                    }
                    .rotationEffect(.degrees(angle))
                    Image(systemName: "arrowtriangle.down.fill").font(.title).foregroundStyle(.primary).offset(y: -14)
                }
                .frame(width: 320, height: 320)
                .accessibilityElement()
                .accessibilityLabel("Wheel with \(names.count) names")
                Text(winner ?? (isSpinning ? "…" : "Ready?")).font(.largeTitle.bold()).contentTransition(.opacity)
                Button("Spin") { spin(names) }.buttonStyle(.borderedProminent).controlSize(.extraLarge).disabled(isSpinning || names.count < 2)
                VStack(alignment: .leading, spacing: 8) {
                    Text("One name on each line").font(.subheadline).foregroundStyle(.secondary)
                    TextEditor(text: $text).frame(minHeight: 150).scrollContentBackground(.hidden).disabled(isSpinning)
                }
                .kCard()
                .frame(maxWidth: 460)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }

    private func spin(_ names: [String]) {
        let index = Int.random(in: names.indices)
        let slice = 360 / Double(names.count)
        // Turns so the middle of the winner's slice, or near it, ends on top.
        let rest = -Double(index) * slice + Double.random(in: -0.4...0.4) * slice
        let base = (angle / 360).rounded(.up) * 360
        isSpinning = true
        winner = nil
        withAnimation(.timingCurve(0.1, 0.7, 0.1, 1, duration: 4)) { angle = base + 360 * 5 + rest }
        Task {
            try? await Task.sleep(for: .seconds(4))
            withAnimation(.bouncy) { winner = names[index] }
            isSpinning = false
            KDevice.tap(.heavy)
        }
    }
}

@available(iOS 26.0, *)
struct KPercentTool: View {
    @State private var part = 15.0
    @State private var whole = 80.0
    @State private var price = 60.0
    @State private var off = 25.0
    @State private var old = 40.0
    @State private var new = 50.0

    var body: some View {
        Form {
            Section("Percent of a Number") {
                number("Percent", $part)
                number("Of", $whole)
                LabeledContent("Is") { result(whole * part / 100) }
            }
            Section("Discount") {
                number("Price", $price)
                number("Percent Off", $off)
                LabeledContent("You Pay") { result(price * (1 - off / 100)) }
                LabeledContent("You Save") { result(price * off / 100) }
            }
            Section("Change") {
                number("From", $old)
                number("To", $new)
                LabeledContent("Changed By") {
                    if old == 0 { Text("–") } else { Text(((new - old) / abs(old)).formatted(.percent.precision(.fractionLength(0...2)).sign(strategy: .always()))).bold() }
                }
            }
        }
    }

    private func number(_ title: String, _ value: Binding<Double>) -> some View {
        LabeledContent(title) { TextField(title, value: value, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
    }

    private func result(_ value: Double) -> some View { Text(value.formatted(.number.precision(.fractionLength(0...2)))).bold().textSelection(.enabled) }
}

@available(iOS 26.0, *)
struct KRatioTool: View {
    @State private var width = 1920
    @State private var height = 1080
    @State private var newWidth = 1280

    var body: some View {
        Form {
            Section("Size") {
                number("Width", $width)
                number("Height", $height)
                if let (a, b) = KToolMath.ratio(width, height) {
                    LabeledContent("Ratio") { Text("\(a) : \(b)").bold() }
                    RoundedRectangle(cornerRadius: 10).fill(.tint.opacity(0.5))
                        .aspectRatio(min(6, max(1 / 6, Double(width) / Double(height))), contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: 160)
                }
            }
            if width > 0 && height > 0 {
                Section("Same Shape, New Size") {
                    number("New Width", $newWidth)
                    LabeledContent("New Height") { Text((Double(newWidth) * Double(height) / Double(width)).formatted(.number.precision(.fractionLength(0...1)))).bold() }
                }
            }
        }
    }

    private func number(_ title: String, _ value: Binding<Int>) -> some View {
        LabeledContent(title) { TextField(title, value: value, format: .number.grouping(.never)).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
    }
}

@available(iOS 26.0, *)
struct KNumberTool: View {
    @State private var number = 2026
    @State private var roman = "MMXXVI"

    var body: some View {
        Form {
            Section("Number") {
                TextField("Number", value: $number, format: .number.grouping(.never)).font(.title).keyboardType(.numberPad)
            }
            Section("Written Other Ways") {
                row("Roman", KToolMath.roman(number) ?? "Only 1 to 3999")
                row("Binary", String(number, radix: 2))
                row("Octal", String(number, radix: 8))
                row("Hexadecimal", String(number, radix: 16, uppercase: true))
                row("In Words", NumberFormatter.localizedString(from: NSNumber(value: number), number: .spellOut))
            }
            Section("Roman to Number") {
                TextField("Roman numerals", text: $roman).textInputAutocapitalization(.characters).autocorrectionDisabled()
                row("Number", KToolMath.number(roman: roman).map { String($0) } ?? "Not a Roman numeral")
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        LabeledContent(title) { Text(value).textSelection(.enabled) }
    }
}

@available(iOS 26.0, *)
struct KReactionTool: View {
    private enum Stage { case ready, waiting, go, early, done }

    @AppStorage("tool.reaction.best") private var best = 0
    @State private var stage = Stage.ready
    @State private var shown = Date.now
    @State private var result = 0
    @State private var waiting: Task<Void, Never>?

    var body: some View {
        let look: (color: Color, title: String, text: String) = switch stage {
        case .ready: (.blue, "Reaction Test", "Tap to start. When it turns green, tap as fast as you can.")
        case .waiting: (.red, "Wait…", "Don't tap yet.")
        case .go: (.green, "Tap!", "")
        case .early: (.orange, "Too Early", "Tap to try again.")
        case .done: (.blue, "\(result) ms", best == result ? "Your best yet! Tap to go again." : "Your best is \(best) ms. Tap to go again.")
        }
        Button(action: tap) {
            VStack(spacing: 10) {
                Text(look.title).font(.system(size: 54, weight: .heavy, design: .rounded))
                Text(look.text).font(.title3)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .padding(30)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(look.color.gradient, in: .rect(cornerRadius: 34))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(20)
        .onDisappear { waiting?.cancel() }
    }

    private func tap() {
        switch stage {
        case .ready, .early, .done:
            stage = .waiting
            waiting = Task {
                try? await Task.sleep(for: .seconds(.random(in: 1.5...4.5)))
                guard !Task.isCancelled else { return }
                shown = .now
                stage = .go
            }
        case .waiting:
            waiting?.cancel()
            stage = .early
        case .go:
            result = max(1, Int(Date.now.timeIntervalSince(shown) * 1000))
            if best == 0 || result < best { best = result }
            stage = .done
        }
    }
}

@available(iOS 26.0, *)
struct KContrastTool: View {
    @State private var text = Color.white
    @State private var page = Color.blue

    var body: some View {
        let ratio = KRGB(text).contrast(with: KRGB(page))
        Form {
            Text("The quick brown fox")
                .font(.title.bold())
                .foregroundStyle(text)
                .frame(maxWidth: .infinity, minHeight: 130)
                .background(page, in: .rect(cornerRadius: 20))
            ColorPicker("Text", selection: $text, supportsOpacity: false)
            ColorPicker("Behind It", selection: $page, supportsOpacity: false)
            Button("Swap") { (text, page) = (page, text) }
            Section {
                LabeledContent("Contrast") { Text("\(ratio.formatted(.number.precision(.fractionLength(2)))) to 1").bold() }
                check("Big text", ratio >= 3)
                check("Normal text", ratio >= 4.5)
                check("Best for everyone", ratio >= 7)
            } footer: {
                Text("The limits are from WCAG, the web's rules for readable text.")
            }
        }
    }

    private func check(_ title: String, _ passes: Bool) -> some View {
        LabeledContent(title) { Label(passes ? "Easy to read" : "Hard to read", systemImage: passes ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(passes ? .green : .red) }
    }
}
