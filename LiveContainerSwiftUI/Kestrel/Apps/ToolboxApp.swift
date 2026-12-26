import SwiftUI
import CoreImage.CIFilterBuiltins
import CoreMotion
import VisionKit
import UIKit

/// Toolbox: everyday tools in one Kestrel app.
@available(iOS 26.0, *)
enum KTool: String, CaseIterable, Identifiable {
    case units, tip, qrMake, scanner, level, focus, habits, countdowns
    case random, text, color, system, clipboard, password, ruler, morse
    case encode, dates, stopwatchLaps, tally
    // Kestrel OS 5.0
    case metronome, sleep, breathe, loudness, score, wheel, percent, ratio, numbers, reaction, contrast

    var id: String { rawValue }

    var name: String {
        switch self {
        case .units: return "Unit Converter"
        case .tip: return "Tip & Split"
        case .qrMake: return "QR Code Maker"
        case .scanner: return "Code & Text Scanner"
        case .level: return "Level"
        case .focus: return "Focus Timer"
        case .habits: return "Habits"
        case .countdowns: return "Countdowns"
        case .random: return "Dice & Random"
        case .text: return "Text Tools"
        case .color: return "Color Mixer"
        case .system: return "Device Info"
        case .clipboard: return "Clipboard History"
        case .password: return "Password Maker"
        case .ruler: return "Ruler"
        case .morse: return "Morse Code"
        case .encode: return "Encode & Decode"
        case .dates: return "Date Calculator"
        case .stopwatchLaps: return "Lap Counter"
        case .tally: return "Tally Counter"
        case .metronome: return "Metronome"
        case .sleep: return "Sleep Sounds"
        case .breathe: return "Breathing"
        case .loudness: return "Sound Meter"
        case .score: return "Scoreboard"
        case .wheel: return "Picker Wheel"
        case .percent: return "Percent & Discount"
        case .ratio: return "Aspect Ratio"
        case .numbers: return "Numbers & Roman"
        case .reaction: return "Reaction Test"
        case .contrast: return "Color Contrast"
        }
    }

    var symbol: String {
        switch self {
        case .units: return "arrow.left.arrow.right"
        case .tip: return "percent"
        case .qrMake: return "qrcode"
        case .scanner: return "qrcode.viewfinder"
        case .level: return "level"
        case .focus: return "timer"
        case .habits: return "checkmark.seal"
        case .countdowns: return "calendar.badge.clock"
        case .random: return "dice"
        case .text: return "textformat"
        case .color: return "eyedropper"
        case .system: return "cpu"
        case .clipboard: return "doc.on.clipboard"
        case .password: return "key"
        case .ruler: return "ruler"
        case .morse: return "dot.radiowaves.right"
        case .encode: return "chevron.left.forwardslash.chevron.right"
        case .dates: return "calendar"
        case .stopwatchLaps: return "figure.run"
        case .tally: return "plus.circle"
        case .metronome: return "metronome.fill"
        case .sleep: return "moon.zzz.fill"
        case .breathe: return "wind"
        case .loudness: return "ear.fill"
        case .score: return "sportscourt.fill"
        case .wheel: return "chart.pie.fill"
        case .percent: return "tag.fill"
        case .ratio: return "aspectratio.fill"
        case .numbers: return "textformat.123"
        case .reaction: return "bolt.fill"
        case .contrast: return "circle.lefthalf.filled"
        }
    }
}

@available(iOS 26.0, *)
extension KTool {
    /// The home page's groups.
    static let groups: [(name: String, tools: [KTool])] = [
        ("Everyday", [.units, .tip, .percent, .dates, .random, .wheel, .tally, .score, .text, .numbers]),
        ("Scan & Make", [.qrMake, .scanner, .password, .color, .contrast, .ratio]),
        ("Time & Habits", [.focus, .habits, .countdowns, .stopwatchLaps]),
        ("Sound & Calm", [.metronome, .sleep, .breathe, .loudness, .reaction]),
        ("Device & Code", [.level, .ruler, .system, .clipboard, .morse, .encode])
    ]

    var color: Color {
        switch self {
        case .units, .system, .scanner: .blue
        case .tip, .habits, .level: .green
        case .qrMake, .encode: .indigo
        case .focus, .tally: .orange
        case .countdowns, .stopwatchLaps: .red
        case .random, .color: .pink
        case .text, .clipboard: .brown
        case .password, .morse: .teal
        case .ruler, .dates: .purple
        case .metronome: .orange
        case .sleep: .indigo
        case .breathe: .teal
        case .loudness: .green
        case .score: .red
        case .wheel: .pink
        case .percent: .green
        case .ratio: .blue
        case .numbers: .brown
        case .reaction: .purple
        case .contrast: .gray
        }
    }
}

@available(iOS 26.0, *)
struct KToolboxApp: View {
    @Environment(\.kPayload) private var payload
    @State private var tool: KTool?
    @State private var search = ""

    private var tools: [KTool] {
        search.isEmpty ? KTool.allCases : KTool.allCases.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationSplitView {
            List(tools, selection: $tool) { item in
                Label {
                    Text(item.name)
                } icon: {
                    KSymbolTile(symbol: item.symbol, color: item.color)
                }
                .tag(item)
            }
            .searchable(text: $search, prompt: "Find a tool")
            .navigationTitle("Toolbox")
            .kPage()
        } detail: {
            NavigationStack {
                if let tool {
                    KToolView(tool: tool).navigationTitle(tool.name).kPage()
                } else {
                    home
                }
            }
        }
        .onAppear {
            if let payload, let match = KTool(rawValue: payload) { tool = match }
        }
    }

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                ForEach(KTool.groups, id: \.name) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(group.name).font(.title3.bold()).accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 14)], spacing: 14) {
                            ForEach(group.tools) { item in
                                Button { tool = item } label: {
                                    VStack(alignment: .leading, spacing: 14) {
                                        KSymbolTile(symbol: item.symbol, color: item.color, size: 44)
                                        Text(item.name).font(.subheadline.weight(.semibold)).lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .kCard(radius: 24, padding: 16)
                                }
                                .buttonStyle(KCardPress())
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("All Tools")
        .kPage()
    }
}

@available(iOS 26.0, *)
struct KToolView: View {
    let tool: KTool

    var body: some View {
        switch tool {
        case .units: KUnitConverter()
        case .tip: KTipSplit()
        case .qrMake: KQRMaker()
        case .scanner: KScannerTool()
        case .level: KLevelTool()
        case .focus: KFocusTimer()
        case .habits: KHabitsTool()
        case .countdowns: KCountdownsTool()
        case .random: KRandomTool()
        case .text: KTextTools()
        case .color: KColorMixer()
        case .system: KDeviceInfo()
        case .clipboard: KClipboardTool()
        case .password: KPasswordMaker()
        case .ruler: KRulerTool()
        case .morse: KMorseTool()
        case .encode: KEncodeTool()
        case .dates: KDateCalculator()
        case .stopwatchLaps: KLapCounter()
        case .tally: KTallyCounter()
        case .metronome: KMetronomeTool()
        case .sleep: KSleepSoundsTool()
        case .breathe: KBreathingTool()
        case .loudness: KSoundMeterTool()
        case .score: KScoreboardTool()
        case .wheel: KPickerWheelTool()
        case .percent: KPercentTool()
        case .ratio: KRatioTool()
        case .numbers: KNumberTool()
        case .reaction: KReactionTool()
        case .contrast: KContrastTool()
        }
    }
}

// MARK: - Unit converter

@available(iOS 26.0, *)
struct KUnitConverter: View {
    enum Kind: String, CaseIterable { case length = "Length", mass = "Weight", temperature = "Temperature", volume = "Volume", speed = "Speed", data = "Data", area = "Area", time = "Time" }
    @State private var kind: Kind = .length
    @State private var input = "1"
    @State private var from = 0
    @State private var to = 1

    private var units: [Dimension] {
        switch kind {
        case .length: let u: [UnitLength] = [.meters, .centimeters, .millimeters, .kilometers, .inches, .feet, .yards, .miles]; return u
        case .mass: let u: [UnitMass] = [.kilograms, .grams, .pounds, .ounces, .stones]; return u
        case .temperature: let u: [UnitTemperature] = [.celsius, .fahrenheit, .kelvin]; return u
        case .volume: let u: [UnitVolume] = [.liters, .milliliters, .gallons, .quarts, .cups, .fluidOunces]; return u
        case .speed: let u: [UnitSpeed] = [.kilometersPerHour, .milesPerHour, .metersPerSecond, .knots]; return u
        case .data: let u: [UnitInformationStorage] = [.bytes, .kilobytes, .megabytes, .gigabytes, .terabytes]; return u
        case .area: let u: [UnitArea] = [.squareMeters, .squareKilometers, .squareFeet, .acres, .hectares]; return u
        case .time: let u: [UnitDuration] = [.seconds, .minutes, .hours]; return u
        }
    }

    private var result: String {
        guard let value = Double(input.replacingOccurrences(of: ",", with: ".")), units.indices.contains(from), units.indices.contains(to) else { return "—" }
        let converted = Measurement(value: value, unit: units[from]).converted(to: units[to])
        return converted.value.formatted(.number.precision(.significantDigits(1...8)))
    }

    var body: some View {
        Form {
            Picker("Kind", selection: $kind) { ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                .onChange(of: kind) { _, _ in from = 0; to = min(1, units.count - 1) }
            TextField("Amount", text: $input).keyboardType(.decimalPad).font(.title2)
            Picker("From", selection: $from) { ForEach(units.indices, id: \.self) { Text(units[$0].symbol).tag($0) } }
            Picker("To", selection: $to) { ForEach(units.indices, id: \.self) { Text(units[$0].symbol).tag($0) } }
            Button("Swap") { swap(&from, &to) }
            Section("Result") {
                Text("\(result) \(units.indices.contains(to) ? units[to].symbol : "")").font(.largeTitle.weight(.semibold)).textSelection(.enabled)
            }
        }
    }
}

// MARK: - Tip and split

@available(iOS 26.0, *)
struct KTipSplit: View {
    @State private var bill = ""
    @State private var tip = 18.0
    @State private var people = 2
    @State private var roundUp = false

    private var total: Double {
        let base = Double(bill.replacingOccurrences(of: ",", with: ".")) ?? 0
        let t = base * (1 + tip / 100)
        return roundUp ? t.rounded(.up) : t
    }

    var body: some View {
        Form {
            TextField("Bill amount", text: $bill).keyboardType(.decimalPad).font(.title2)
            VStack(alignment: .leading) {
                Text("Tip \(Int(tip))%")
                Slider(value: $tip, in: 0...35, step: 1)
                HStack { ForEach([10.0, 15, 18, 20, 25], id: \.self) { p in Button("\(Int(p))%") { tip = p }.buttonStyle(.bordered) } }
            }
            Stepper("People: \(people)", value: $people, in: 1...50)
            Toggle("Round the total up", isOn: $roundUp)
            Section("Each person pays") {
                Text(total / Double(people), format: .currency(code: Locale.current.currency?.identifier ?? "USD")).font(.largeTitle.weight(.semibold))
                LabeledContent("Total", value: total.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD")))
            }
        }
    }
}

// MARK: - QR maker

@available(iOS 26.0, *)
struct KQRMaker: View {
    @State private var text = "https://"
    @State private var saved: String?

    private var image: UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    var body: some View {
        Form {
            TextField("Text or link", text: $text, axis: .vertical).textInputAutocapitalization(.never)
            if let image {
                Image(uiImage: image).interpolation(.none).resizable().scaledToFit().frame(maxWidth: 280).frame(maxWidth: .infinity)
                ShareLink(item: Image(uiImage: image), preview: SharePreview("QR code", image: Image(uiImage: image)))
                Button("Save to Kestrel Photos") {
                    if let data = image.pngData() {
                        let url = KStore.folder("Photos").appendingPathComponent("QR \(Int(Date().timeIntervalSince1970)).png")
                        try? data.write(to: url)
                        saved = "Saved to Photos."
                    }
                }
            }
            if let saved { Text(saved).foregroundStyle(.secondary) }
        }
    }
}

// MARK: - Scanner

@available(iOS 26.0, *)
struct KScannerTool: View {
    @State private var found: [String] = []
    @State private var scanning = false

    var body: some View {
        Form {
            if DataScannerViewController.isSupported {
                Button(scanning ? "Stop Scanning" : "Start Scanning") { scanning.toggle() }
                if scanning {
                    KDataScanner { value in
                        if !found.contains(value) { found.insert(value, at: 0) }
                    }
                    .frame(height: 320)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            } else {
                Text("This device can't scan codes and text with the camera.").foregroundStyle(.secondary)
            }
            Section("Found") {
                if found.isEmpty { Text("Point the camera at a QR code, barcode or text.").foregroundStyle(.secondary) }
                ForEach(found, id: \.self) { item in
                    HStack {
                        Text(item).lineLimit(3).textSelection(.enabled)
                        Spacer()
                        Button { UIPasteboard.general.string = item } label: { Image(systemName: "doc.on.doc") }.buttonStyle(.borderless)
                    }
                }
            }
        }
    }
}

@available(iOS 26.0, *)
struct KDataScanner: UIViewControllerRepresentable {
    var onFound: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.barcode(), .text()], qualityLevel: .balanced, recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        try? vc.startScanning()
        return vc
    }

    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ vc: DataScannerViewController, coordinator: Coordinator) {
        vc.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFound: onFound) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onFound: (String) -> Void
        init(onFound: @escaping (String) -> Void) { self.onFound = onFound }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            switch item {
            case .barcode(let code): if let v = code.payloadStringValue { onFound(v) }
            case .text(let text): onFound(text.transcript)
            @unknown default: break
            }
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let code) = item, let v = code.payloadStringValue { onFound(v) }
            }
        }
    }
}

// MARK: - Level

@available(iOS 26.0, *)
final class KLevelModel: ObservableObject {
    @Published var pitch = 0.0
    @Published var roll = 0.0
    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let m = motion else { return }
            self?.pitch = m.attitude.pitch * 180 / .pi
            self?.roll = m.attitude.roll * 180 / .pi
        }
    }

    func stop() { manager.stopDeviceMotionUpdates() }
}

@available(iOS 26.0, *)
struct KLevelTool: View {
    @StateObject private var model = KLevelModel()

    private var flat: Bool { abs(model.pitch) < 1 && abs(model.roll) < 1 }

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle().stroke(.secondary.opacity(0.4), lineWidth: 2).frame(width: 240, height: 240)
                Circle().stroke(.secondary.opacity(0.4), lineWidth: 1).frame(width: 40, height: 40)
                Circle()
                    .fill(flat ? Color.green : Color.orange)
                    .frame(width: 36, height: 36)
                    .offset(x: max(-100, min(100, model.roll * 4)), y: max(-100, min(100, model.pitch * 4)))
                    .animation(.easeOut(duration: 0.1), value: model.roll)
            }
            Text(String(format: "%.1f°  %.1f°", model.roll, model.pitch)).font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit()
            Text(flat ? "Level" : "Lay the iPad on the surface").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }
}

// MARK: - Focus timer

@available(iOS 26.0, *)
struct KFocusTimer: View {
    @AppStorage("tool.focus.work") private var workMinutes = 25
    @AppStorage("tool.focus.break") private var breakMinutes = 5
    @AppStorage("tool.focus.done") private var sessionsDone = 0
    @ObservedObject private var timers = KTimers.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let left = Int(timers.focusLeft(at: context.date).rounded(.up))
            VStack(spacing: 20) {
                Text(timers.onBreak ? "Break" : "Focus").font(.title2.weight(.semibold)).foregroundStyle(timers.onBreak ? .green : .orange)
                Text(String(format: "%02d:%02d", left / 60, left % 60)).font(.system(size: 80, weight: .semibold, design: .rounded)).monospacedDigit()
                HStack(spacing: 16) {
                    Button(timers.focusEnds != nil ? "Pause" : "Start") { timers.toggleFocus() }.buttonStyle(.borderedProminent)
                    Button("Reset") { timers.resetFocus() }.buttonStyle(.bordered)
                    Button("Skip") { timers.skipFocus() }.buttonStyle(.bordered)
                }
                Form {
                    Stepper("Focus: \(workMinutes) min", value: $workMinutes, in: 5...90, step: 5)
                    Stepper("Break: \(breakMinutes) min", value: $breakMinutes, in: 1...30)
                    LabeledContent("Sessions done", value: "\(sessionsDone)")
                }
                .frame(maxHeight: 220)
            }
            .padding()
        }
    }
}

// MARK: - Habits

struct KHabit: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var days: [String] = []
}

@available(iOS 26.0, *)
struct KHabitsTool: View {
    @State private var habits: [KHabit] = KStore.load([KHabit].self, from: "habits.json") ?? []
    @State private var newName = ""

    private static let dayFormat: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f }()
    private var today: String { Self.dayFormat.string(from: Date()) }

    private func streak(_ habit: KHabit) -> Int {
        var count = 0
        var day = Date()
        while habit.days.contains(Self.dayFormat.string(from: day)) {
            count += 1
            day = Calendar.current.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("New habit", text: $newName)
                    Button("Add") {
                        guard !newName.isEmpty else { return }
                        habits.append(KHabit(name: newName)); newName = ""; save()
                    }
                }
            }
            Section("Today") {
                ForEach($habits) { $habit in
                    Button {
                        if let i = habit.days.firstIndex(of: today) { habit.days.remove(at: i) } else { habit.days.append(today) }
                        save()
                    } label: {
                        HStack {
                            Image(systemName: habit.days.contains(today) ? "checkmark.circle.fill" : "circle").foregroundStyle(habit.days.contains(today) ? .green : .secondary)
                            Text(habit.name).foregroundStyle(.primary)
                            Spacer()
                            Text("\(streak(habit)) day streak").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { habits.remove(atOffsets: $0); save() }
            }
        }
    }

    private func save() { KStore.save(habits, to: "habits.json") }
}

// MARK: - Countdowns

struct KCountdown: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var date: Date
}

@available(iOS 26.0, *)
struct KCountdownsTool: View {
    @State private var items: [KCountdown] = KStore.load([KCountdown].self, from: "countdowns.json") ?? []
    @State private var name = ""
    @State private var date = Date().addingTimeInterval(86400 * 7)

    var body: some View {
        Form {
            Section("Add") {
                TextField("Event", text: $name)
                DatePicker("Date", selection: $date)
                Button("Add Countdown") {
                    guard !name.isEmpty else { return }
                    items.append(KCountdown(name: name, date: date)); name = ""
                    items.sort { $0.date < $1.date }; KStore.save(items, to: "countdowns.json")
                }
            }
            Section {
                ForEach(items) { item in
                    HStack {
                        VStack(alignment: .leading) { Text(item.name); Text(item.date, style: .date).font(.caption).foregroundStyle(.secondary) }
                        Spacer()
                        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: item.date)).day ?? 0
                        Text(days == 0 ? "Today" : days > 0 ? "\(days) days" : "\(-days) days ago").font(.title3.weight(.semibold)).monospacedDigit()
                    }
                }
                .onDelete { items.remove(atOffsets: $0); KStore.save(items, to: "countdowns.json") }
            }
        }
    }
}

// MARK: - Random

@available(iOS 26.0, *)
struct KRandomTool: View {
    @State private var dice = 2
    @State private var sides = 6
    @State private var rolled: [Int] = []
    @State private var coin: String?
    @State private var low = 1
    @State private var high = 100
    @State private var number: Int?
    @State private var list = "Pizza\nTacos\nSushi"
    @State private var picked: String?

    var body: some View {
        Form {
            Section("Dice") {
                Stepper("\(dice) dice", value: $dice, in: 1...10)
                Picker("Sides", selection: $sides) { ForEach([4, 6, 8, 10, 12, 20], id: \.self) { Text("d\($0)").tag($0) } }
                Button("Roll") { rolled = (0..<dice).map { _ in Int.random(in: 1...sides) }; KDevice.tap() }
                if !rolled.isEmpty { Text("\(rolled.map(String.init).joined(separator: "  "))  =  \(rolled.reduce(0, +))").font(.title2.weight(.semibold)) }
            }
            Section("Coin") {
                Button("Flip") { coin = Bool.random() ? "Heads" : "Tails"; KDevice.tap() }
                if let coin { Text(coin).font(.title2.weight(.semibold)) }
            }
            Section("Number") {
                Stepper("From \(low)", value: $low, in: -1000...high)
                Stepper("To \(high)", value: $high, in: low...100000)
                Button("Pick") { number = Int.random(in: low...high) }
                if let number { Text("\(number)").font(.largeTitle.weight(.semibold)) }
            }
            Section("Pick from a list (one per line)") {
                TextEditor(text: $list).frame(minHeight: 90)
                Button("Pick One") { picked = list.split(separator: "\n").map(String.init).filter { !$0.isEmpty }.randomElement() }
                if let picked { Text(picked).font(.title2.weight(.semibold)) }
            }
        }
    }
}

// MARK: - Text tools

@available(iOS 26.0, *)
struct KTextTools: View {
    @State private var text = ""

    private var words: Int { text.split { $0.isWhitespace || $0.isNewline }.count }
    private var sentences: Int { text.split { ".!?".contains($0) }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count }

    var body: some View {
        Form {
            TextEditor(text: $text).frame(minHeight: 180)
            Section("Counts") {
                LabeledContent("Characters", value: "\(text.count)")
                LabeledContent("Words", value: "\(words)")
                LabeledContent("Sentences", value: "\(sentences)")
                LabeledContent("Lines", value: "\(text.isEmpty ? 0 : text.components(separatedBy: "\n").count)")
                LabeledContent("Reading time", value: "\(max(1, words / 200)) min")
            }
            Section("Change") {
                Button("UPPERCASE") { text = text.uppercased() }
                Button("lowercase") { text = text.lowercased() }
                Button("Title Case") { text = text.capitalized }
                Button("Remove extra spaces") { text = text.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ") }
                Button("Reverse") { text = String(text.reversed()) }
                Button("Sort lines A to Z") { text = text.components(separatedBy: "\n").sorted().joined(separator: "\n") }
                Button("Copy") { UIPasteboard.general.string = text }
            }
        }
    }
}

// MARK: - Color mixer

@available(iOS 26.0, *)
struct KColorMixer: View {
    @State private var color = Color.orange

    private var parts: (Int, Int, Int) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Int(max(0, min(1, r)) * 255), Int(max(0, min(1, g)) * 255), Int(max(0, min(1, b)) * 255))
    }

    var body: some View {
        let p = parts
        let hex = String(format: "#%02X%02X%02X", p.0, p.1, p.2)
        Form {
            RoundedRectangle(cornerRadius: 20).fill(color).frame(height: 160)
            ColorPicker("Color", selection: $color, supportsOpacity: false)
            LabeledContent("Hex", value: hex)
            LabeledContent("RGB", value: "\(p.0), \(p.1), \(p.2)")
            Button("Copy Hex") { UIPasteboard.general.string = hex }
            Button("Random Color") { color = Color(hue: .random(in: 0...1), saturation: .random(in: 0.4...1), brightness: .random(in: 0.4...1)) }
        }
    }
}

// MARK: - Device info

@available(iOS 26.0, *)
struct KDeviceInfo: View {
    @ObservedObject private var battery = KBattery.shared

    private var storage: (free: Int64, total: Int64) {
        let values = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey])
        return (values?.volumeAvailableCapacityForImportantUsage ?? 0, Int64(values?.volumeTotalCapacity ?? 0))
    }

    private var thermal: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "Normal"
        case .fair: return "Warm"
        case .serious: return "Hot"
        case .critical: return "Very hot"
        @unknown default: return "Unknown"
        }
    }

    var body: some View {
        let s = storage
        Form {
            LabeledContent("System", value: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
            LabeledContent("Model", value: UIDevice.current.model)
            LabeledContent("Processor cores", value: "\(ProcessInfo.processInfo.activeProcessorCount)")
            LabeledContent("Memory", value: ByteCountFormatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory), countStyle: .memory))
            LabeledContent("Storage free", value: "\(ByteCountFormatter.string(fromByteCount: s.free, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: s.total, countStyle: .file))")
            LabeledContent("Battery", value: "\(battery.percent)%")
            LabeledContent("Low Power Mode", value: ProcessInfo.processInfo.isLowPowerModeEnabled ? "On" : "Off")
            LabeledContent("Temperature", value: thermal)
            LabeledContent("Running for", value: Duration.seconds(ProcessInfo.processInfo.systemUptime).formatted(.units(allowed: [.days, .hours, .minutes], width: .abbreviated)))
            LabeledContent("Screen", value: "\(Int(UIScreen.main.nativeBounds.width)) × \(Int(UIScreen.main.nativeBounds.height))")
        }
    }
}

// MARK: - Clipboard history

@available(iOS 26.0, *)
final class KClipboardWatcher: ObservableObject {
    static let shared = KClipboardWatcher()
    @Published var items: [String] = UserDefaults.standard.stringArray(forKey: "tool.clipboard") ?? []
    private var lastChange = -1

    /// Saves what is on the clipboard when Kestrel looks (never in the background).
    func capture() {
        let board = UIPasteboard.general
        guard board.changeCount != lastChange else { return }
        lastChange = board.changeCount
        guard board.hasStrings, let text = board.string, !text.isEmpty else { return }
        items.removeAll { $0 == text }
        items.insert(text, at: 0)
        if items.count > 50 { items.removeLast(items.count - 50) }
        UserDefaults.standard.set(items, forKey: "tool.clipboard")
    }

    func clear() {
        items = []
        UserDefaults.standard.set(items, forKey: "tool.clipboard")
    }
}

@available(iOS 26.0, *)
struct KClipboardTool: View {
    @ObservedObject private var watcher = KClipboardWatcher.shared

    var body: some View {
        Form {
            Section {
                Button("Save What's on the Clipboard") { watcher.capture() }
                if !watcher.items.isEmpty { Button("Clear History", role: .destructive) { watcher.clear() } }
            } footer: {
                Text("Tap Save to keep what you copied. Your iPad may ask to allow pasting. Up to 50 items stay on this iPad.")
            }
            Section("History") {
                ForEach(watcher.items, id: \.self) { item in
                    Button { UIPasteboard.general.string = item } label: { Text(item).lineLimit(3).foregroundStyle(.primary) }
                }
            }
        }
    }
}

// MARK: - Password maker

@available(iOS 26.0, *)
struct KPasswordMaker: View {
    @State private var length = 16.0
    @State private var digits = true
    @State private var symbols = true
    @State private var password = ""

    private func make() {
        var pool = Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ")
        if digits { pool += Array("23456789") }
        if symbols { pool += Array("!@#$%&*?-_+=") }
        password = String((0..<Int(length)).map { _ in pool.randomElement()! })
    }

    var body: some View {
        Form {
            Text(password.isEmpty ? "Tap Make" : password).font(.system(.title3, design: .monospaced)).textSelection(.enabled)
            Slider(value: $length, in: 8...40, step: 1) { Text("Length") }
            Text("\(Int(length)) characters").foregroundStyle(.secondary)
            Toggle("Numbers", isOn: $digits)
            Toggle("Symbols", isOn: $symbols)
            Button("Make") { make() }
            Button("Copy") { UIPasteboard.general.string = password }.disabled(password.isEmpty)
        }
        .onAppear(perform: make)
    }
}

// MARK: - Ruler

@available(iOS 26.0, *)
struct KRulerTool: View {
    @State private var inches = false

    /// Points per centimeter on this iPad (about 264 px per inch at 2x on most iPads).
    private var pointsPerCm: CGFloat { (264.0 / UIScreen.main.scale) / 2.54 }

    var body: some View {
        VStack(alignment: .leading) {
            Picker("Units", selection: $inches) { Text("cm").tag(false); Text("in").tag(true) }.pickerStyle(.segmented).padding()
            Canvas { ctx, size in
                let unit = inches ? pointsPerCm * 2.54 : pointsPerCm
                let steps = inches ? 8 : 10
                var i = 0
                var x: CGFloat = 0
                while x < size.width {
                    let major = i % steps == 0
                    let half = i % (steps / 2) == 0
                    let h: CGFloat = major ? 50 : half ? 34 : 20
                    ctx.stroke(Path { p in p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: h)) }, with: .color(.primary), lineWidth: 1)
                    if major { ctx.draw(Text("\(i / steps)").font(.caption), at: CGPoint(x: x + 8, y: 62)) }
                    i += 1
                    x = CGFloat(i) * unit / CGFloat(steps)
                }
            }
            .frame(height: 90)
            Text("Lay something along the top edge. Accuracy depends on your iPad model.").font(.footnote).foregroundStyle(.secondary).padding()
            Spacer()
        }
    }
}

// MARK: - Morse

@available(iOS 26.0, *)
struct KMorseTool: View {
    @State private var text = "SOS"
    private static let table: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.", "G": "--.", "H": "....", "I": "..", "J": ".---",
        "K": "-.-", "L": ".-..", "M": "--", "N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.", "S": "...", "T": "-",
        "U": "..-", "V": "...-", "W": ".--", "X": "-..-", "Y": "-.--", "Z": "--..", "0": "-----", "1": ".----", "2": "..---",
        "3": "...--", "4": "....-", "5": ".....", "6": "-....", "7": "--...", "8": "---..", "9": "----."
    ]

    private var morse: String { text.uppercased().map { $0 == " " ? "/" : (Self.table[$0] ?? "") }.joined(separator: " ") }

    var body: some View {
        Form {
            TextField("Text", text: $text)
            Text(morse).font(.system(.title2, design: .monospaced)).textSelection(.enabled)
            Button("Flash It with the Flashlight") { Task { await flash() } }
        }
    }

    @MainActor
    private func flash() async {
        for symbol in morse {
            switch symbol {
            case ".": KDevice.setTorch(true); try? await Task.sleep(for: .milliseconds(200)); KDevice.setTorch(false)
            case "-": KDevice.setTorch(true); try? await Task.sleep(for: .milliseconds(600)); KDevice.setTorch(false)
            default: try? await Task.sleep(for: .milliseconds(400))
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }
}

// MARK: - Encode

@available(iOS 26.0, *)
struct KEncodeTool: View {
    @State private var input = ""
    @State private var mode = 0

    private var output: String {
        switch mode {
        case 0: return Data(input.utf8).base64EncodedString()
        case 1: return Data(base64Encoded: input).flatMap { String(data: $0, encoding: .utf8) } ?? "Not valid Base64"
        case 2: return input.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        case 3: return input.removingPercentEncoding ?? "Not valid"
        default: return input.unicodeScalars.map { String(format: "%02x", $0.value) }.joined(separator: " ")
        }
    }

    var body: some View {
        Form {
            Picker("Mode", selection: $mode) {
                Text("Base64 encode").tag(0); Text("Base64 decode").tag(1); Text("URL encode").tag(2); Text("URL decode").tag(3); Text("Hex").tag(4)
            }
            TextField("Input", text: $input, axis: .vertical).textInputAutocapitalization(.never).autocorrectionDisabled()
            Text(output).font(.system(.body, design: .monospaced)).textSelection(.enabled)
            Button("Copy Result") { UIPasteboard.general.string = output }
        }
    }
}

// MARK: - Dates

@available(iOS 26.0, *)
struct KDateCalculator: View {
    @State private var start = Date()
    @State private var end = Date().addingTimeInterval(86400 * 30)
    @State private var addDays = 30
    @State private var birthday = Calendar.current.date(byAdding: .year, value: -20, to: Date()) ?? Date()

    var body: some View {
        Form {
            Section("Between two dates") {
                DatePicker("From", selection: $start, displayedComponents: .date)
                DatePicker("To", selection: $end, displayedComponents: .date)
                let comps = Calendar.current.dateComponents([.day, .weekOfYear], from: start, to: end)
                LabeledContent("Days", value: "\(comps.day ?? 0)")
                LabeledContent("Weeks", value: "\((comps.day ?? 0) / 7)")
            }
            Section("Add days") {
                Stepper("\(addDays) days", value: $addDays, in: -3650...3650)
                LabeledContent("Lands on", value: (Calendar.current.date(byAdding: .day, value: addDays, to: start) ?? start).formatted(date: .complete, time: .omitted))
            }
            Section("Age") {
                DatePicker("Born", selection: $birthday, displayedComponents: .date)
                let age = Calendar.current.dateComponents([.year, .month, .day], from: birthday, to: Date())
                LabeledContent("Age", value: "\(age.year ?? 0) years, \(age.month ?? 0) months, \(age.day ?? 0) days")
            }
        }
    }
}

// MARK: - Laps

@available(iOS 26.0, *)
struct KLapCounter: View {
    @State private var laps: [Date] = []
    @State private var start: Date?

    var body: some View {
        Form {
            HStack {
                Button(start == nil ? "Start" : "Lap") {
                    if start == nil { start = Date() } else { laps.append(Date()) }
                    KDevice.tap()
                }
                .buttonStyle(.borderedProminent)
                Button("Reset") { start = nil; laps = [] }.buttonStyle(.bordered)
            }
            if let start {
                TimelineView(.periodic(from: .now, by: 0.1)) { ctx in
                    Text(Duration.seconds(ctx.date.timeIntervalSince(start)).formatted(.time(pattern: .minuteSecond(padMinuteToLength: 2, fractionalSecondsLength: 1))))
                        .font(.system(size: 54, weight: .semibold, design: .rounded)).monospacedDigit()
                }
            }
            ForEach(Array(laps.enumerated()).reversed(), id: \.offset) { index, time in
                let previous = index == 0 ? (start ?? time) : laps[index - 1]
                LabeledContent("Lap \(index + 1)", value: String(format: "%.1f s", time.timeIntervalSince(previous)))
            }
        }
    }
}

// MARK: - Tally

@available(iOS 26.0, *)
struct KTallyCounter: View {
    @AppStorage("tool.tally") private var count = 0
    @AppStorage("tool.tally.step") private var step = 1

    var body: some View {
        VStack(spacing: 24) {
            Text("\(count)").font(.system(size: 120, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText())
            HStack(spacing: 20) {
                Button { withAnimation { count -= step } } label: { Image(systemName: "minus").font(.largeTitle).frame(width: 90, height: 90) }.buttonStyle(.bordered)
                Button { withAnimation { count += step }; KDevice.tap() } label: { Image(systemName: "plus").font(.largeTitle).frame(width: 130, height: 130) }.buttonStyle(.borderedProminent)
            }
            Stepper("Step: \(step)", value: $step, in: 1...100).frame(maxWidth: 260)
            Button("Reset", role: .destructive) { count = 0 }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
