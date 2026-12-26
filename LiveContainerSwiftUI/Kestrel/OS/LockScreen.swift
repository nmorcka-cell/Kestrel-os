import SwiftUI

/// Lock screen clock fonts.
@available(iOS 26.0, *)
enum KLockFont: Int, CaseIterable, Identifiable {
    case rounded, classic, serif, mono, condensed, thin

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .rounded: return "Rounded"
        case .classic: return "Classic"
        case .serif: return "Serif"
        case .mono: return "Mono"
        case .condensed: return "Tall"
        case .thin: return "Light"
        }
    }

    func font(size: CGFloat) -> Font {
        switch self {
        case .rounded: return .system(size: size, weight: .bold, design: .rounded)
        case .classic: return .system(size: size, weight: .semibold)
        case .serif: return .system(size: size, weight: .bold, design: .serif)
        case .mono: return .system(size: size, weight: .medium, design: .monospaced)
        case .condensed: return .system(size: size, weight: .heavy).width(.compressed)
        case .thin: return .system(size: size, weight: .thin, design: .rounded)
        }
    }
}

/// Lock screen clock colors.
@available(iOS 26.0, *)
enum KLockColor {
    static let colors: [Color] = [.white, Color(red: 1, green: 0.85, blue: 0.55), Color(red: 0.6, green: 0.9, blue: 1),
                                  Color(red: 1, green: 0.6, blue: 0.75), Color(red: 0.7, green: 1, blue: 0.7), .black]
}

/// Widgets the lock screen can show under the clock.
@available(iOS 26.0, *)
enum KLockWidget: String, CaseIterable, Identifiable {
    case weather, battery, nextAlarm, screenTime, focus

    var id: String { rawValue }

    var name: String {
        switch self {
        case .weather: return "Weather"
        case .battery: return "Battery"
        case .nextAlarm: return "Next Alarm"
        case .screenTime: return "Screen Time"
        case .focus: return "Focus"
        }
    }
}

@available(iOS 26.0, *)
struct LockScreen: View {
    @EnvironmentObject private var os: OSState
    @ObservedObject private var store = KNotificationStore.shared
    @ObservedObject private var music = KMusicPlayer.shared
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @AppStorage(SettingsKey.lockClock) private var lockClock = 0
    @AppStorage(SettingsKey.lockFont) private var lockFont = 0
    @AppStorage(SettingsKey.lockColor) private var lockColor = 0
    @AppStorage(SettingsKey.lockClockTop) private var clockLow = false
    @State private var drag: CGFloat = 0

    private var clockStyle: LockClockStyle { LockClockStyle(rawValue: lockClock) ?? .frosted }
    private var notes: [KNote] { Array(store.notes.prefix(4)) }
    /// The clock is big while nothing sits under it, and makes room for
    /// notifications and music, like the adaptive clock.
    private var clockSize: CGFloat { notes.isEmpty && music.current == nil ? 190 : 124 }

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()

            if clockLow { Spacer(minLength: 20) }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 0) {
                    Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.title3.weight(.semibold))
                    LockClockText(text: TimeText.time(context.date, use24h: use24h),
                                  size: clockSize,
                                  style: clockStyle,
                                  font: KLockFont(rawValue: lockFont) ?? .rounded,
                                  color: KLockColor.colors[min(max(lockColor, 0), KLockColor.colors.count - 1)])
                }
                .foregroundStyle(.white)
            }
            .padding(.top, clockLow ? 0 : (notes.isEmpty ? 64 : 34))
            .padding(.horizontal, 20)
            .onLongPressGesture(minimumDuration: 0.6) {
                KDevice.tap(.medium)
                os.customizingLock = true
            }

            LockWidgets()
                .padding(.top, 6)

            if music.current != nil {
                KLockNowPlaying()
                    .frame(maxWidth: 520)
                    .padding(.horizontal, 24)
                    .padding(.top, 18)
            }

            GlassEffectContainer(spacing: 12) {
                VStack(spacing: 10) {
                    ForEach(notes) { note in
                        KNoteCard(note: note)
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                    if store.notes.count > 1 {
                        Button {
                            store.clear()
                        } label: {
                            Label(store.notes.count > 4 ? "Clear All (\(store.notes.count))" : "Clear All", systemImage: "xmark")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .kestrelGlass(Capsule(), interactive: true)
                    }
                }
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 24)
            .padding(.top, 22)

            Spacer(minLength: 12)

            HStack {
                GlassCircleButton(symbol: os.flashlightOn ? "flashlight.on.fill" : "flashlight.off.fill", size: 56, isOn: os.flashlightOn, onTint: .yellow) {
                    os.flashlightOn.toggle()
                }
                .accessibilityLabel("Flashlight")
                Spacer()
                Button {
                    os.unlock()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "chevron.compact.up")
                            .font(.system(size: 30, weight: .medium))
                        Text("Swipe up to unlock")
                            .font(.footnote.weight(.semibold))
                    }
                    .foregroundStyle(.white.opacity(0.9))
                }
                .buttonStyle(.plain)
                Spacer()
                GlassCircleButton(symbol: "camera.fill", size: 56) {
                    os.unlock()
                    os.open(.camera)
                }
                .accessibilityLabel("Camera")
            }
            .frame(maxWidth: 620)
            .padding(.horizontal, 36)
            .padding(.bottom, 26)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, .dark)
        .contentShape(Rectangle())
        .offset(y: min(0, drag))
        .opacity(1 + Double(min(0, drag)) / 500)
        .gesture(
            DragGesture()
                .onChanged { value in drag = value.translation.height }
                .onEnded { value in
                    if value.translation.height < -120 || value.predictedEndTranslation.height < -300 {
                        os.unlock()
                    } else if value.translation.width < -150 {
                        os.unlock()
                        os.open(.camera)
                    }
                    withAnimation(.spring()) { drag = 0 }
                }
        )
        .sheet(isPresented: $os.customizingLock) {
            KLockCustomizer()
                .presentationDetents([.medium, .large])
        }
    }
}

/// The big lock screen clock.
@available(iOS 26.0, *)
struct LockClockText: View {
    let text: String
    let size: CGFloat
    let style: LockClockStyle
    var font: KLockFont = .rounded
    var color: Color = .white

    var body: some View {
        let base = Text(text)
            .font(font.font(size: size))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .contentTransition(.numericText())
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: size)

        if style == .frosted {
            base
                .foregroundStyle(
                    LinearGradient(colors: [color.opacity(0.95), color.opacity(0.55)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .blendMode(color == .black ? .normal : .plusLighter)
                .shadow(color: .white.opacity(0.35), radius: 1, y: -1)
                .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
        } else {
            base
                .foregroundStyle(color)
                .shadow(color: .black.opacity(0.2), radius: 6)
        }
    }
}

/// Small glass widgets under the lock screen clock, as picked in Customize.
@available(iOS 26.0, *)
struct LockWidgets: View {
    @EnvironmentObject private var os: OSState
    @AppStorage("app.weather.city") private var cityIndex = 0
    @AppStorage(SettingsKey.lockWidgets) private var picked = "weather,battery,nextAlarm"
    @ObservedObject private var battery = KBattery.shared

    var body: some View {
        let widgets = picked.split(separator: ",").compactMap { KLockWidget(rawValue: String($0)) }
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                ForEach(widgets) { widget in
                    pill(for: widget)
                }
            }
        }
    }

    @ViewBuilder
    private func pill(for widget: KLockWidget) -> some View {
        switch widget {
        case .weather:
            let city = WeatherData.cities[max(0, min(cityIndex, WeatherData.cities.count - 1))]
            let now = WeatherData.current(for: city)
            pill(symbol: now.symbol, text: "\(now.temp)°", multicolor: true)
        case .battery:
            pill(symbol: battery.symbol, text: "\(battery.percent)%", multicolor: false)
        case .nextAlarm:
            if let next = KAlarmStore.shared.nextAlarmText {
                pill(symbol: "alarm.fill", text: next, multicolor: false)
            }
        case .screenTime:
            pill(symbol: "hourglass", text: KScreenTime.format(KScreenTime.total(on: Date())), multicolor: false)
        case .focus:
            if let focus = os.focus {
                pill(symbol: focus.symbol, text: focus.name, multicolor: false)
            }
        }
    }

    private func pill(symbol: String, text: String, multicolor: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .symbolRenderingMode(multicolor ? .multicolor : .monochrome)
            Text(text).monospacedDigit()
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .kestrelGlass(Capsule())
    }
}

/// Music controls on the lock screen while something plays, with artwork
/// that slowly moves.
@available(iOS 26.0, *)
struct KLockNowPlaying: View {
    @ObservedObject private var music = KMusicPlayer.shared
    @State private var spin = false

    var body: some View {
        HStack(spacing: 14) {
            KArtwork(track: music.current, size: 64)
                .scaleEffect(music.isPlaying && spin ? 1.04 : 1)
                .animation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true), value: spin)
                .onAppear { spin = true }
            VStack(alignment: .leading, spacing: 3) {
                Text(music.current?.title ?? "").font(.headline).lineLimit(1)
                Text(music.current?.artist ?? "").font(.subheadline).opacity(0.75).lineLimit(1)
                ProgressView(value: music.progress)
                    .tint(.white)
            }
            HStack(spacing: 16) {
                Button { music.previous() } label: { Image(systemName: "backward.fill") }
                Button { music.toggle() } label: {
                    Image(systemName: music.isPlaying ? "pause.fill" : "play.fill").font(.title2)
                        .contentTransition(.symbolEffect(.replace))
                }
                Button { music.next() } label: { Image(systemName: "forward.fill") }
            }
            .buttonStyle(.plain)
            .font(.title3)
        }
        .foregroundStyle(.white)
        .padding(16)
        .kestrelGlass(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// Customize the lock screen: clock font, color, glass and widgets.
@available(iOS 26.0, *)
struct KLockCustomizer: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.lockClock) private var lockClock = 0
    @AppStorage(SettingsKey.lockFont) private var lockFont = 0
    @AppStorage(SettingsKey.lockColor) private var lockColor = 0
    @AppStorage(SettingsKey.lockClockTop) private var clockLow = false
    @AppStorage(SettingsKey.lockWidgets) private var picked = "weather,battery,nextAlarm"
    @AppStorage(SettingsKey.wallpaper) private var wallpaper = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ZStack {
                        WallpaperView(index: wallpaper)
                        LockClockText(text: "9:41", size: 80,
                                      style: LockClockStyle(rawValue: lockClock) ?? .frosted,
                                      font: KLockFont(rawValue: lockFont) ?? .rounded,
                                      color: KLockColor.colors[min(max(lockColor, 0), KLockColor.colors.count - 1)])
                    }
                    .frame(height: 160)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .listRowInsets(EdgeInsets())
                }
                Section("Clock") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(KLockFont.allCases) { font in
                                Button {
                                    lockFont = font.rawValue
                                } label: {
                                    VStack {
                                        Text("12").font(font.font(size: 30))
                                        Text(font.name).font(.caption)
                                    }
                                    .frame(width: 70, height: 70)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(lockFont == font.rawValue ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.12)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    HStack {
                        Text("Color")
                        Spacer()
                        ForEach(KLockColor.colors.indices, id: \.self) { i in
                            Circle().fill(KLockColor.colors[i])
                                .frame(width: 26, height: 26)
                                .overlay(Circle().stroke(Color.accentColor, lineWidth: lockColor == i ? 3 : 0))
                                .onTapGesture { lockColor = i }
                        }
                    }
                    Picker("Look", selection: $lockClock) {
                        ForEach(LockClockStyle.allCases) { style in
                            Text(style.name).tag(style.rawValue)
                        }
                    }
                    Toggle("Clock lower on the screen", isOn: $clockLow)
                }
                Section("Widgets") {
                    ForEach(KLockWidget.allCases) { widget in
                        Toggle(widget.name, isOn: Binding(
                            get: { picked.split(separator: ",").contains(Substring(widget.rawValue)) },
                            set: { on in
                                var list = picked.split(separator: ",").map(String.init)
                                list.removeAll { $0 == widget.rawValue }
                                if on { list.append(widget.rawValue) }
                                picked = list.joined(separator: ",")
                            }))
                    }
                }
                Section("Wallpaper") {
                    KWallpaperPicker()
                }
            }
            .navigationTitle("Customize Lock Screen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
