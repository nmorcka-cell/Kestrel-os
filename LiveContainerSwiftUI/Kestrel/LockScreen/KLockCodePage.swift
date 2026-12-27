//
//  KLockCodePage.swift
//  Kestrel OS
//
//  Settings > Lock Screen > Passcode & Doodle.
//
import SwiftUI

/// The row in Settings > Lock Screen.
@available(iOS 26.0, *)
struct KPasscodeSection: View {
    @State private var text = ""

    var body: some View {
        Section {
            NavigationLink { KLockCodePage() } label: {
                LabeledContent { Text(text) } label: { Label("Passcode & Doodle", systemImage: "lock.fill") }
            }
        } footer: {
            Text("A passcode, a doodle you draw or a pattern of dots for Kestrel's own lock screen, with key shapes, inks and layouts to pick from. It isn't your iPad's passcode: no app can change that one.")
        }
        .onAppear { text = Self.summary }
    }

    static var summary: String {
        guard KPasscode.isSet else { return "Off" }
        if KPasscode.hasDoodle { return "Doodle" }
        return KPasscode.hasPattern ? "Pattern" : "On"
    }
}

@available(iOS 26.0, *)
struct KLockCodePage: View {
    enum Setup: String, Identifiable {
        case code, doodle, pattern
        var id: String { rawValue }
    }

    @AppStorage("os.lockAfter") private var lockAfter = -1
    @State private var isOpen = !KPasscode.isSet
    @State private var style = KPadStyle.load()
    @State private var setup: Setup?
    @State private var usesFace = KPasscode.usesFace
    @State private var strictness = KPasscode.secret?.strictness ?? .normal
    @State private var confirmOff = false
    @State private var problem: String?
    /// Changes when the secret does, which SwiftUI can't see by itself.
    @State private var version = 0

    var body: some View {
        Group {
            if isOpen { form } else { gate }
        }
        .navigationTitle("Passcode & Doodle")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: style) { _, new in new.save() }
        .sheet(item: $setup, onDismiss: { version += 1 }) { item in
            switch item {
            case .code: KCodeSetup()
            case .doodle: KDoodleSetup(style: style)
            case .pattern: KPatternSetup(style: style)
            }
        }
        .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    /// The current passcode first, so nobody changes it on an open iPad.
    private var gate: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.13, green: 0.13, blue: 0.32), Color(red: 0.05, green: 0.24, blue: 0.34)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            KCodePad(kind: KPasscode.kind, style: gateStyle, title: "Enter your passcode to change it") { code in
                let isRight = KPasscode.check(code)
                if isRight { withAnimation { isOpen = true } } else if KPasscode.waitSeconds > 0 {
                    problem = "Too many wrong tries. Try again in \(max(1, KPasscode.waitSeconds / 60)) min."
                }
                return isRight
            }
            .padding(24)
        }
        .environment(\.colorScheme, .dark)
    }

    private var gateStyle: KPadStyle {
        var plain = style
        plain.layout = .grid
        plain.size = 0.9
        return plain
    }

    private var form: some View {
        let isSet = KPasscode.isSet
        return Form {
            Section {
                Button(isSet ? "Change Passcode" : "Turn Passcode On", systemImage: "key.fill") { setup = .code }
                if isSet {
                    LabeledContent("Kind", value: KPasscode.kind.name)
                    Button("Turn Passcode Off", systemImage: "lock.open", role: .destructive) { confirmOff = true }
                }
            } header: {
                Text("Passcode")
            } footer: {
                Text("Only a scrambled form of it is kept, in this iPad's Keychain. It stays out of backups. If you forget it, delete Kestrel OS and install it again.")
            }
            .confirmationDialog("Turn the passcode off?", isPresented: $confirmOff, titleVisibility: .visible) {
                Button("Turn Off", role: .destructive) {
                    KPasscode.clear()
                    usesFace = false
                    version += 1
                }
            } message: {
                Text("This also removes your doodle and pattern.")
            }

            Section {
                Button(KPasscode.hasDoodle ? "Change Doodle" : "Set Up a Doodle", systemImage: "scribble.variable") { setup = .doodle }
                if KPasscode.hasDoodle {
                    Picker("Match", selection: $strictness) {
                        ForEach(KDoodleStrictness.allCases) { Text($0.name).tag($0) }
                    }
                    .onChange(of: strictness) { _, new in KPasscode.change { $0.strictness = new } }
                    Button("Remove Doodle", role: .destructive) { KPasscode.change { $0.doodles = nil }; version += 1 }
                }
                Button(KPasscode.hasPattern ? "Change Pattern" : "Set Up a Pattern", systemImage: "circle.grid.3x3.fill") { setup = .pattern }
                if KPasscode.hasPattern {
                    Button("Remove Pattern", role: .destructive) { KPasscode.change { $0.pattern = nil }; version += 1 }
                }
                if let name = KPasscode.faceName {
                    Toggle("Unlock with \(name)", isOn: $usesFace)
                        .onChange(of: usesFace) { _, new in KPasscode.usesFace = new }
                }
            } header: {
                Text("Quicker Ways In")
            } footer: {
                Text(isSet
                     ? "Your passcode always works too. After 5 wrong tries, only the passcode does. A doodle is easier to copy than a passcode if someone watches you draw it."
                     : "Turn the passcode on first. It's the way back in if a doodle won't match.")
            }
            .disabled(!isSet)

            Section {
                Picker("Lock When You Leave Kestrel", selection: $lockAfter) {
                    Text("Never").tag(-1)
                    Text("Right Away").tag(0)
                    Text("After 1 Minute").tag(60)
                    Text("After 5 Minutes").tag(300)
                    Text("After 15 Minutes").tag(900)
                    Text("After 1 Hour").tag(3600)
                }
            } footer: {
                Text("With a passcode on, Kestrel also locks each time it starts.")
            }

            looks
        }
        .kPage()
        .id(version)
    }

    // MARK: Looks

    @ViewBuilder private var looks: some View {
        Section("Style") {
            preview
                .listRowInsets(EdgeInsets())
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(KPadStyle.presets, id: \.name) { preset in
                        Button {
                            KDevice.tap()
                            withAnimation(.snappy) { style = preset.style }
                        } label: {
                            VStack(spacing: 6) {
                                KPadKey(digit: "5", style: small(preset.style))
                                    .frame(width: 62, height: 62)
                                    .background(Color(red: 0.10, green: 0.16, blue: 0.34), in: .rect(cornerRadius: 16))
                                    .allowsHitTesting(false)
                                Text(preset.name).font(.caption)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(preset.name) style")
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
        Section("Keys") {
            Picker("Shape", selection: $style.shape) { ForEach(KPadStyle.KeyShape.allCases) { Text($0.name).tag($0) } }
            Picker("Look", selection: $style.look) { ForEach(KPadStyle.KeyLook.allCases) { Text($0.name).tag($0) } }
            KHexPicker(title: "Color", text: $style.color)
            Picker("Numbers", selection: $style.font) { ForEach(KLockFont.allCases) { Text($0.name).tag($0.rawValue) } }
            Toggle("Letters under the Numbers", isOn: $style.hasLetters)
            Picker("When Pressed", selection: $style.press) { ForEach(KPadStyle.Press.allCases) { Text($0.name).tag($0) } }
            LabeledContent("Size") { Slider(value: $style.size, in: 0.75...1.3) }
        }
        Section {
            Picker("Layout", selection: $style.layout) { ForEach(KPadStyle.Layout.allCases) { Text($0.name).tag($0) } }
            Toggle("Mix Up the Numbers", isOn: $style.isShuffled)
            Picker("Entry Dots", selection: $style.dots) { ForEach(KPadStyle.Dots.allCases) { Text($0.name).tag($0) } }
            Picker("Behind the Pad", selection: $style.backdrop) { ForEach(KPadStyle.Backdrop.allCases) { Text($0.name).tag($0) } }
            TextField("Your own words, like Enter Passcode", text: $style.title)
        } header: {
            Text("Pad")
        } footer: {
            Text("Mixed up numbers sit in a new place each time, so smudges and glances give nothing away.")
        }
        Section {
            Picker("Ink", selection: $style.ink) { ForEach(KPadStyle.Ink.allCases) { Text($0.name).tag($0) } }
            KHexPicker(title: "Ink Color", text: $style.inkColor)
            LabeledContent("Thickness") { Slider(value: $style.inkWidth, in: 3...22) }
        } header: {
            Text("Doodle and Pattern")
        } footer: {
            Text("Invisible ink shows nothing while you draw.")
        }
    }

    private var preview: some View {
        HStack(spacing: 26) {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { i in
                        if style.dots != .hidden {
                            Image(systemName: i < 2 ? style.dots.symbol + ".fill" : style.dots.symbol).font(.caption2)
                                .foregroundStyle(i < 2 ? style.tint : .white)
                        }
                    }
                }
                .frame(height: 14)
                ForEach([["1", "2", "3"], ["4", "5", "6"]], id: \.self) { row in
                    HStack(spacing: 10) { ForEach(row, id: \.self) { KPadKey(digit: $0, style: small(style)) } }
                }
            }
            Canvas { context, size in
                style.draw([Self.sample(size)], in: &context, size: size)
            }
            .frame(width: 130, height: 130)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background {
            ZStack {
                LinearGradient(colors: [Color(red: 0.18, green: 0.14, blue: 0.46), Color(red: 0.08, green: 0.52, blue: 0.62)], startPoint: .topLeading, endPoint: .bottomTrailing)
                switch style.backdrop {
                case .blur, .dim: Color.black.opacity(0.25)
                case .clear: Color.clear
                case .black: Color.black
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func small(_ style: KPadStyle) -> KPadStyle {
        var copy = style
        copy.size = 0.66
        return copy
    }

    /// A little bird-like squiggle, to show the ink.
    private static func sample(_ size: CGSize) -> [CGPoint] {
        (0...60).map { i in
            let t = Double(i) / 60 * 2 * .pi
            return CGPoint(x: size.width * (0.5 + 0.38 * sin(t)), y: size.height * (0.5 + 0.30 * sin(2 * t)))
        }
    }
}

/// A color picker that keeps its color as text.
@available(iOS 26.0, *)
struct KHexPicker: View {
    let title: String
    @Binding var text: String
    @Environment(\.self) private var environment

    var body: some View {
        ColorPicker(title, selection: Binding(get: { KHex.color(text) }, set: { text = KHex.text($0, in: environment) }), supportsOpacity: false)
    }
}

// MARK: - Setting up

/// The frame around each setup sheet.
@available(iOS 26.0, *)
private struct KSetupFrame<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
                .background(LinearGradient(colors: [Color(red: 0.13, green: 0.13, blue: 0.32), Color(red: 0.05, green: 0.24, blue: 0.34)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
                .foregroundStyle(.white)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .environment(\.colorScheme, .dark)
        .presentationDetents([.large])
        .interactiveDismissDisabled()
    }
}

/// Pick a kind, enter it, enter it again.
@available(iOS 26.0, *)
struct KCodeSetup: View {
    @Environment(\.dismiss) private var dismiss
    @State private var kind = KPasscode.isSet ? KPasscode.kind : .six
    @State private var first: String?
    @State private var note: String?

    private var plain: KPadStyle {
        var style = KPadStyle.load()
        style.layout = .grid
        style.isShuffled = false
        style.size = min(style.size, 0.95)
        return style
    }

    var body: some View {
        KSetupFrame(title: "New Passcode") {
            VStack(spacing: 24) {
                Picker("Kind", selection: $kind) { ForEach(KCodeKind.allCases) { Text($0.name).tag($0) } }
                    .pickerStyle(.menu)
                    .onChange(of: kind) { _, _ in first = nil; note = nil }
                KCodePad(kind: kind, style: plain, title: note ?? (first == nil ? "Enter a new passcode" : "Enter it once more")) { code in
                    if let first {
                        guard first == code else {
                            self.first = nil
                            note = "They didn't match. Start again."
                            return false
                        }
                        if KPasscode.set(code, kind: kind) { dismiss() } else { note = "Couldn't save it on this iPad." }
                        return true
                    }
                    if let problem = kind.problem(with: code) { note = problem; return false }
                    note = nil
                    first = code
                    return true
                }
                .id(kind)
            }
        }
    }
}

/// Draw it three times, then once to try it.
@available(iOS 26.0, *)
struct KDoodleSetup: View {
    let style: KPadStyle
    @Environment(\.dismiss) private var dismiss
    @State private var tries: [KDoodle] = []
    @State private var note = "Draw your doodle. Any size, one stroke or more."
    @State private var worked = false

    /// The ink has to show here, even when it's invisible on the lock screen.
    private var ink: KPadStyle {
        var copy = style
        if copy.ink == .hidden { copy.ink = .marker }
        return copy
    }

    var body: some View {
        KSetupFrame(title: "Your Doodle") {
            VStack(spacing: 20) {
                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { step in
                        Capsule().fill(.white.opacity(step < tries.count || worked ? 0.95 : 0.25)).frame(width: 44, height: 5)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Step \(min(tries.count + 1, 4)) of 4")
                Text(note).font(.headline).multilineTextAlignment(.center).frame(minHeight: 48)
                KDoodleCanvas(style: ink, hint: "Draw here", isEnabled: !worked, onDone: take)
                    .frame(maxWidth: 480, maxHeight: 480)
                    .aspectRatio(1, contentMode: .fit)
                HStack(spacing: 24) {
                    if !tries.isEmpty { Button("Start Over") { tries = []; worked = false; note = "Draw your doodle. Any size, one stroke or more." } }
                    if worked {
                        Button("Use This Doodle") {
                            if KPasscode.change({ $0.doodles = tries; if $0.strictness == nil { $0.strictness = .normal } }) {
                                dismiss()
                            } else {
                                note = "This copy of Kestrel can't reach the Keychain, so it can't keep a doodle safely."
                            }
                        }
                        .buttonStyle(.glassProminent)
                    }
                }
                .frame(minHeight: 44)
                Text("Draw it the same way each time: same strokes, same order, same direction.")
                    .font(.footnote).opacity(0.75).multilineTextAlignment(.center)
            }
        }
    }

    private func take(_ drawn: [[CGPoint]]) {
        guard let doodle = KDoodle(drawn) else { note = "Draw something bigger."; return }
        if tries.isEmpty, let problem = KDoodle.problem(with: drawn) { note = problem; return }
        let limit = (KPasscode.secret?.strictness ?? .normal).limit
        if tries.count == 3 {
            worked = tries.contains { $0.distance(to: doodle) <= limit }
            note = worked ? "That works. Your doodle is ready." : "That one didn't match. Try again, or start over with something simpler."
            return
        }
        // Practice drawings that differ would let too much in, or you out.
        guard tries.allSatisfy({ $0.distance(to: doodle) <= KDoodleStrictness.relaxed.limit }) else {
            KDevice.tap(.heavy)
            note = tries.first?.strokes.count == doodle.strokes.count
                ? "That looked different. Draw it again."
                : "The first one had \(tries.first?.strokes.count ?? 1) strokes and this one had \(doodle.strokes.count). Draw it again."
            return
        }
        KDevice.tap()
        withAnimation(.snappy) { tries.append(doodle) }
        note = tries.count < 3 ? "Good. Draw it again." : "Now draw it once more to try it."
    }
}

/// Join the dots twice.
@available(iOS 26.0, *)
struct KPatternSetup: View {
    let style: KPadStyle
    @Environment(\.dismiss) private var dismiss
    @State private var size = KPasscode.patternSize
    @State private var first: [Int]?
    @State private var note = "Join at least 4 dots with one line."

    private var ink: KPadStyle {
        var copy = style
        if copy.ink == .hidden { copy.ink = .marker }
        return copy
    }

    var body: some View {
        KSetupFrame(title: "Your Pattern") {
            VStack(spacing: 24) {
                Picker("Dots", selection: $size) {
                    Text("3 by 3").tag(3)
                    Text("4 by 4").tag(4)
                    Text("5 by 5").tag(5)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 320)
                .onChange(of: size) { _, _ in first = nil; note = "Join at least 4 dots with one line." }
                Text(note).font(.headline).multilineTextAlignment(.center)
                KPatternGrid(style: ink, size: size) { path in
                    guard path.count >= 4 else { note = "Use at least 4 dots."; return }
                    guard let first else { self.first = path; note = "Draw it once more."; return }
                    guard first == path else { self.first = nil; note = "They didn't match. Start again."; return }
                    let hash = KCodeHash(KPasscode.text(path)), dots = size
                    if KPasscode.change({ $0.pattern = hash; $0.patternSize = dots }) { dismiss() } else { note = "Couldn't save it on this iPad." }
                }
                .frame(maxWidth: 400, maxHeight: 400)
            }
        }
    }
}
