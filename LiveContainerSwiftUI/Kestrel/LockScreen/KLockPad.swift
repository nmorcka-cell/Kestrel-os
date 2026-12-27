//
//  KLockPad.swift
//  Kestrel OS
//
//  The pad over the lock screen: passcode keys, a doodle or a pattern.
//
import SwiftUI

/// Keys or a text field for a passcode. The caller says whether it was right.
@available(iOS 26.0, *)
struct KCodePad: View {
    var kind: KCodeKind
    var style: KPadStyle
    var title: String
    var isEnabled = true
    let onCode: (String) -> Bool
    @State private var entry = ""
    @State private var shakes = 0
    @State private var digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
    @FocusState private var isFocused: Bool

    private var keySize: CGFloat { 76 * CGFloat(style.size) }

    var body: some View {
        VStack(spacing: 22) {
            Text(title)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            if kind.usesKeypad {
                dots.modifier(KShake(shakes: shakes))
                keypad
                    .disabled(!isEnabled)
                    .opacity(isEnabled ? 1 : 0.4)
            } else {
                field.modifier(KShake(shakes: shakes))
            }
        }
        .foregroundStyle(.white)
        .onAppear {
            if style.isShuffled { digits.shuffle() }
            isFocused = true
        }
        // A keyboard works too.
        .focusable(kind.usesKeypad)
        .focusEffectDisabled()
        .focused($isFocused)
        .onKeyPress(characters: .decimalDigits) { press in
            guard kind.usesKeypad, isEnabled else { return .ignored }
            add(press.characters)
            return .handled
        }
        .onKeyPress(.delete) {
            guard kind.usesKeypad, !entry.isEmpty else { return .ignored }
            entry.removeLast()
            return .handled
        }
        .onKeyPress(.return) {
            guard kind.usesKeypad, kind.length == nil, !entry.isEmpty else { return .ignored }
            submit()
            return .handled
        }
    }

    // MARK: Parts

    @ViewBuilder private var dots: some View {
        HStack(spacing: 14) {
            if style.dots == .hidden {
                Image(systemName: "eye.slash").font(.footnote).opacity(0.6)
            } else {
                ForEach(0..<(kind.length ?? max(entry.count, 1)), id: \.self) { index in
                    let isOn = index < entry.count
                    Image(systemName: isOn ? style.dots.symbol + ".fill" : style.dots.symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isOn ? style.tint : .white.opacity(0.8))
                        .scaleEffect(isOn ? 1.15 : 1)
                        .animation(.spring(response: 0.25, dampingFraction: 0.5), value: isOn)
                }
            }
        }
        .frame(height: 22)
        .accessibilityElement()
        .accessibilityLabel(style.dots == .hidden ? "Passcode" : "\(entry.count) entered")
    }

    private var field: some View {
        HStack(spacing: 10) {
            SecureField("Passcode", text: $entry)
                .textContentType(.oneTimeCode)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($isFocused)
                .submitLabel(.go)
                .onSubmit(submit)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(.white.opacity(0.14), in: .capsule)
            Button("Go", systemImage: "arrow.right", action: submit)
                .labelStyle(.iconOnly)
                .font(.headline)
                .frame(width: 50, height: 50)
                .background(.white.opacity(0.2), in: .circle)
                .buttonStyle(.plain)
                .disabled(entry.isEmpty)
        }
        .frame(maxWidth: 360)
        .disabled(!isEnabled)
    }

    @ViewBuilder private var keypad: some View {
        if style.layout == .dial { dial } else { grid }
    }

    private var grid: some View {
        GlassEffectContainer(spacing: 6) {
            VStack(spacing: 16 * CGFloat(style.size)) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: 22 * CGFloat(style.size)) {
                        ForEach(0..<3, id: \.self) { column in key(digits[row * 3 + column]) }
                    }
                }
                HStack(spacing: 22 * CGFloat(style.size)) {
                    if kind.length == nil {
                        side("Go", symbol: "arrow.right", isOn: !entry.isEmpty, action: submit)
                    } else {
                        Color.clear.frame(width: keySize, height: keySize)
                    }
                    key(digits[9])
                    side("Delete", symbol: "delete.left", isOn: !entry.isEmpty) { if !entry.isEmpty { entry.removeLast() } }
                }
            }
        }
    }

    /// Ten keys around a circle.
    private var dial: some View {
        let radius = keySize * 1.95
        return GlassEffectContainer(spacing: 4) {
            ZStack {
                Circle().strokeBorder(.white.opacity(0.16), lineWidth: keySize * 1.12)
                    .frame(width: radius * 2 + keySize * 1.12, height: radius * 2 + keySize * 1.12)
                ForEach(digits.indices, id: \.self) { index in
                    let angle = Double(index) / 10 * 2 * .pi - .pi / 2
                    key(digits[index])
                        .offset(x: radius * cos(angle), y: radius * sin(angle))
                }
                VStack(spacing: 6) {
                    side("Delete", symbol: "delete.left", isOn: !entry.isEmpty) { if !entry.isEmpty { entry.removeLast() } }
                    if kind.length == nil { side("Go", symbol: "arrow.right", isOn: !entry.isEmpty, action: submit) }
                }
            }
        }
    }

    private func side(_ name: String, symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            KDevice.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 24 * CGFloat(style.size), weight: .medium))
                .frame(width: keySize, height: keySize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isOn ? 1 : 0.35)
        .disabled(!isOn)
        .accessibilityLabel(name)
    }

    private func key(_ digit: String) -> some View {
        Button { add(digit) } label: {
            KPadKey(digit: digit, style: style)
        }
        .buttonStyle(KKeyPress(style: style))
        .accessibilityLabel(digit)
        .accessibilityAddTraits(.isKeyboardKey)
    }

    // MARK: Entry

    private func add(_ digit: String) {
        KDevice.tap()
        guard entry.count < (kind.length ?? 32) else { return }
        entry += digit
        if entry.count == kind.length { submit() }
    }

    private func submit() {
        guard isEnabled, !entry.isEmpty else { return }
        let code = entry
        entry = ""
        if !onCode(code) {
            withAnimation(.linear(duration: 0.4)) { shakes += 1 }
            KDevice.tap(.heavy)
            if style.isShuffled { withAnimation(.snappy) { digits.shuffle() } }
        }
    }
}

/// One key.
@available(iOS 26.0, *)
struct KPadKey: View {
    let digit: String
    var style: KPadStyle

    private static let letters = ["2": "abc", "3": "def", "4": "ghi", "5": "jkl", "6": "mno", "7": "pqrs", "8": "tuv", "9": "wxyz"]
    private var size: CGFloat { 76 * CGFloat(style.size) }
    /// Dark digits on a light solid key.
    private var isDark: Bool { style.look == .solid && style.shape != .none }

    var body: some View {
        let outline = KKeyOutline(kind: style.shape)
        VStack(spacing: -2) {
            Text(digit)
                .font((KLockFont(rawValue: style.font) ?? .rounded).font(size: 33 * CGFloat(style.size)))
            if style.hasLetters, let letters = Self.letters[digit] {
                Text(letters).font(.system(size: 10 * CGFloat(style.size), weight: .semibold)).opacity(0.7)
            }
        }
        .foregroundStyle(isDark ? Color.black.opacity(0.82) : (style.look == .neon || style.shape == .none ? style.tint : .white))
        .shadow(color: style.look == .neon ? style.tint : .clear, radius: 8)
        .frame(width: size, height: size)
        .modifier(KKeyBack(outline: outline, style: style))
        .contentShape(outline)
    }
}

@available(iOS 26.0, *)
private struct KKeyBack: ViewModifier {
    let outline: KKeyOutline
    let style: KPadStyle

    @ViewBuilder func body(content: Content) -> some View {
        if style.shape == .none {
            content
        } else {
            switch style.look {
            case .glass: content.glassEffect(.clear.tint(style.color == "FFFFFF" ? nil : style.tint.opacity(0.35)).interactive(), in: outline)
            case .soft: content.background(outline.fill(style.tint.opacity(0.22)))
            case .outline: content.background(outline.strokeBorder(style.tint.opacity(0.9), lineWidth: 1.6))
            case .solid: content.background(outline.fill(style.tint.gradient).shadow(color: .black.opacity(0.25), radius: 6, y: 4))
            case .neon:
                content.background(outline.strokeBorder(style.tint, lineWidth: 2).shadow(color: style.tint, radius: 7).shadow(color: style.tint.opacity(0.7), radius: 16))
            }
        }
    }
}

/// A quick shake for a wrong try.
struct KShake: GeometryEffect {
    var shakes: Int
    var animatableData: CGFloat

    init(shakes: Int) {
        self.shakes = shakes
        animatableData = CGFloat(shakes)
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 11 * sin(animatableData * .pi * 6), y: 0))
    }
}

/// What sits behind the pad.
@available(iOS 26.0, *)
struct KPadBackdrop: View {
    var backdrop: KPadStyle.Backdrop

    var body: some View {
        switch backdrop {
        case .blur: Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
        case .dim: Color.black.opacity(0.55).ignoresSafeArea()
        case .clear: Color.black.opacity(0.12).ignoresSafeArea()
        case .black: Color.black.ignoresSafeArea()
        }
    }
}

/// The pad over the lock screen.
@available(iOS 26.0, *)
struct KPasscodePad: View {
    enum Way { case code, doodle, pattern }

    @EnvironmentObject private var os: OSState
    @State private var way = KPasscodePad.firstWay
    @State private var note: String?
    @State private var wait = KPasscode.waitSeconds
    @State private var shakes = 0
    @State private var faceName: String?
    private let style = KPadStyle.load()

    static var firstWay: Way {
        if KPasscode.needsCode { return .code }
        if KPasscode.hasDoodle { return .doodle }
        return KPasscode.hasPattern ? .pattern : .code
    }

    var body: some View {
        ZStack {
            KPadBackdrop(backdrop: style.backdrop)
            VStack(spacing: 26) {
                Spacer(minLength: 0)
                switch way {
                case .code:
                    KCodePad(kind: KPasscode.kind, style: style, title: title, isEnabled: wait == 0) { code in
                        answer(KPasscode.check(code), else: "Wrong passcode. Try again.")
                    }
                case .doodle:
                    VStack(spacing: 18) {
                        Text(title).font(.title3.weight(.semibold))
                        KDoodleCanvas(style: style, hint: "Draw your doodle") { drawn in
                            let isRight = KDoodle(drawn).map { KPasscode.check(doodle: $0) } ?? false
                            answer(isRight, else: "Not quite. Try again.")
                        }
                        .frame(maxWidth: 460, maxHeight: 460)
                        .aspectRatio(1, contentMode: .fit)
                    }
                    .modifier(KShake(shakes: shakes))
                case .pattern:
                    VStack(spacing: 18) {
                        Text(title).font(.title3.weight(.semibold))
                        KPatternGrid(style: style, size: KPasscode.patternSize) { path in
                            answer(KPasscode.check(pattern: path), else: "Wrong pattern. Try again.")
                        }
                        .frame(maxWidth: 380, maxHeight: 380)
                    }
                    .modifier(KShake(shakes: shakes))
                }
                Spacer(minLength: 0)
                bottom
            }
            .frame(maxWidth: .infinity, alignment: alignment)
            .padding(.horizontal, 40)
            .padding(.vertical, 26)
            .foregroundStyle(.white)
        }
        .environment(\.colorScheme, .dark)
        .task {
            faceName = KPasscode.usesFace && !KPasscode.needsCode ? KPasscode.faceName : nil
            if faceName != nil { await tryFace() }
        }
        .task(id: wait > 0) {
            while wait > 0, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000)
                wait = KPasscode.waitSeconds
            }
        }
    }

    private var alignment: Alignment {
        guard way == .code, KPasscode.kind.usesKeypad else { return .center }
        switch style.layout {
        case .left: return .leading
        case .right: return .trailing
        case .grid, .dial: return .center
        }
    }

    private var title: String {
        if wait > 0 { return wait >= 60 ? "Try again in \((wait + 59) / 60) min" : "Try again in \(wait) seconds" }
        if let note { return note }
        switch way {
        case .code: return style.title.isEmpty ? "Enter Passcode" : style.title
        case .doodle: return "Draw to Unlock"
        case .pattern: return "Join the Dots"
        }
    }

    private var bottom: some View {
        HStack(spacing: 28) {
            Button("Cancel") { withAnimation { os.askingPasscode = false } }
            if way != .code {
                Button("Use Passcode") { switchTo(.code) }
            } else if !KPasscode.needsCode {
                if KPasscode.hasDoodle { Button("Use Doodle") { switchTo(.doodle) } }
                if KPasscode.hasPattern { Button("Use Pattern") { switchTo(.pattern) } }
            }
            if let faceName {
                Button(faceName, systemImage: faceName == "Face ID" ? "faceid" : "touchid") { Task { await tryFace() } }
            }
        }
        .font(.body.weight(.medium))
        .buttonStyle(.plain)
        .frame(minHeight: 44)
        .frame(maxWidth: .infinity)
    }

    private func switchTo(_ next: Way) {
        note = nil
        withAnimation(.snappy) { way = next }
    }

    private func tryFace() async {
        if await KPasscode.checkFace(), os.isLocked { open() }
    }

    private func open() {
        os.passcodeAccepted = true
        os.unlock()
    }

    private func answer(_ isRight: Bool, else text: String) -> Bool {
        if isRight { open(); return true }
        note = text
        wait = KPasscode.waitSeconds
        if way != .code {
            withAnimation(.linear(duration: 0.4)) { shakes += 1 }
            KDevice.tap(.heavy)
        }
        if KPasscode.needsCode, way != .code {
            faceName = nil
            withAnimation(.snappy) { way = .code }
            note = "Enter your passcode to go on."
        }
        return false
    }
}
