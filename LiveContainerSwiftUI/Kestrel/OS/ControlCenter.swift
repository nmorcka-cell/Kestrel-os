import SwiftUI

/// The controls you can add to Control Center.
@available(iOS 26.0, *)
enum KControl: String, CaseIterable, Identifiable {
    case flashlight, darkMode, timer, stopwatch, alarm, calculator, camera
    case quickNote, quickReminder, voiceMemo, translate, assistant, screenTime
    case lowPower, lock, spotlight, windows, perch, textSize, wallpaper, music
    case exitButton

    var id: String { rawValue }

    var name: String {
        switch self {
        case .flashlight: return "Flashlight"
        case .darkMode: return "Dark Mode"
        case .timer: return "Timer"
        case .stopwatch: return "Stopwatch"
        case .alarm: return "Alarm"
        case .calculator: return "Calculator"
        case .camera: return "Camera"
        case .quickNote: return "Quick Note"
        case .quickReminder: return "Quick Reminder"
        case .voiceMemo: return "Voice Memo"
        case .translate: return "Translate"
        case .assistant: return "Kestrel Assist"
        case .screenTime: return "Screen Time"
        case .lowPower: return "Battery"
        case .lock: return "Lock Screen"
        case .spotlight: return "Spotlight"
        case .windows: return "Show All Windows"
        case .perch: return "Perch"
        case .textSize: return "Text Size"
        case .wallpaper: return "Wallpaper"
        case .music: return "Music"
        case .exitButton: return "Exit Button"
        }
    }

    var symbol: String {
        switch self {
        case .flashlight: return "flashlight.on.fill"
        case .darkMode: return "circle.lefthalf.filled"
        case .timer: return "timer"
        case .stopwatch: return "stopwatch.fill"
        case .alarm: return "alarm.fill"
        case .calculator: return "plus.forwardslash.minus"
        case .camera: return "camera.fill"
        case .quickNote: return "note.text.badge.plus"
        case .quickReminder: return "checklist.unchecked"
        case .voiceMemo: return "waveform"
        case .translate: return "character.bubble.fill"
        case .assistant: return "sparkles"
        case .screenTime: return "hourglass"
        case .lowPower: return "battery.50percent"
        case .lock: return "lock.fill"
        case .spotlight: return "magnifyingglass"
        case .windows: return "rectangle.3.group"
        case .perch: return "puzzlepiece.extension.fill"
        case .textSize: return "textformat.size"
        case .wallpaper: return "photo.on.rectangle"
        case .music: return "music.note"
        case .exitButton: return "circle.circle"
        }
    }
}

@available(iOS 26.0, *)
enum KControlCenterLayout {
    static let storageKey = "os.controlCenter"
    static let defaults: [KControl] = [.flashlight, .darkMode, .timer, .calculator, .camera, .quickNote, .quickReminder, .lock, .exitButton]

    static func load() -> [KControl] {
        guard let raw = UserDefaults.standard.string(forKey: storageKey) else { return defaults }
        return raw.split(separator: ",").compactMap { KControl(rawValue: String($0)) }
    }

    static func save(_ controls: [KControl]) {
        UserDefaults.standard.set(controls.map { $0.rawValue }.joined(separator: ","), forKey: storageKey)
    }
}

/// A glass Control Center that drops down from the top right corner.
@available(iOS 26.0, *)
struct ControlCenterView: View {
    @EnvironmentObject private var os: OSState
    @ObservedObject private var music = KMusicPlayer.shared
    @AppStorage(SettingsKey.appearance) private var appearance = 0
    @AppStorage(SettingsKey.accent) private var accent = 0
    @AppStorage(SettingsKey.textSize) private var textSize = 2
    @State private var controls = KControlCenterLayout.load()
    @State private var editing = false
    @State private var drag: CGFloat = 0

    private var accentColor: Color { Theme.accent(accent) }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture { os.toggleControlCenter(false) }

            ScrollView(showsIndicators: false) {
                GlassEffectContainer(spacing: 14) {
                    VStack(spacing: 14) {
                        HStack(spacing: 14) {
                            connectivity
                            nowPlaying
                        }
                        HStack(alignment: .top, spacing: 14) {
                            GlassSlider(value: $os.brightness, symbol: "sun.max.fill", minimum: 0.05)
                            GlassSlider(value: $music.volume, symbol: music.volume < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill", minimum: 0)
                            focusModule
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(64), spacing: 12), count: 5), spacing: 12) {
                            ForEach(controls) { control in
                                button(for: control)
                            }
                        }
                        Button {
                            editing = true
                        } label: {
                            Label("Edit Controls", systemImage: "plus.circle")
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.glass)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 40)
                    .padding(.bottom, 30)
                }
            }
            .frame(maxWidth: 420)
            .padding(.trailing, 8)
            .offset(y: min(0, drag))
            .simultaneousGesture(
                DragGesture(minimumDistance: 25)
                    .onChanged { value in
                        if value.translation.height < 0 && abs(value.translation.height) > abs(value.translation.width) {
                            drag = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if value.translation.height < -110 {
                            os.toggleControlCenter(false)
                        }
                        withAnimation(.spring()) { drag = 0 }
                    }
            )
        }
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
        .sheet(isPresented: $editing) {
            KControlEditor(controls: $controls)
                .presentationDetents([.large])
        }
    }

    private var connectivity: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                GlassCircleButton(symbol: "airplane", size: 52, isOn: os.airplaneOn, onTint: .orange) {
                    withAnimation(.snappy) {
                        os.airplaneOn.toggle()
                        if os.airplaneOn {
                            os.wifiOn = false
                            os.bluetoothOn = false
                        }
                    }
                }
                .accessibilityLabel("Airplane mode (Kestrel only)")
                GlassCircleButton(symbol: "wifi", size: 52, isOn: os.wifiOn, onTint: accentColor) {
                    withAnimation(.snappy) { os.wifiOn.toggle() }
                }
                .accessibilityLabel("Wi-Fi icon")
            }
            HStack(spacing: 12) {
                GlassCircleButton(symbol: "dot.radiowaves.left.and.right", size: 52, isOn: os.bluetoothOn, onTint: accentColor) {
                    withAnimation(.snappy) { os.bluetoothOn.toggle() }
                }
                .accessibilityLabel("Wireless icon")
                GlassCircleButton(symbol: "flashlight.on.fill", size: 52, isOn: os.flashlightOn, onTint: .yellow) {
                    withAnimation(.snappy) { os.flashlightOn.toggle() }
                }
                .accessibilityLabel("Flashlight")
            }
        }
        .padding(14)
        .kestrelGlass(RoundedRectangle(cornerRadius: 34, style: .continuous))
    }

    private var nowPlaying: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                KArtwork(track: music.current, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(music.current?.title ?? "Not Playing").font(.subheadline.weight(.semibold))
                    Text(music.current?.artist ?? "Music").font(.caption).opacity(0.7)
                }
                .lineLimit(1)
            }
            .onTapGesture {
                os.toggleControlCenter(false)
                os.open(.music)
            }
            HStack(spacing: 0) {
                Spacer()
                Button { music.previous() } label: { Image(systemName: "backward.fill") }
                Spacer()
                Button { music.toggle() } label: {
                    Image(systemName: music.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title2)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(music.isPlaying ? "Pause" : "Play")
                Spacer()
                Button { music.next() } label: { Image(systemName: "forward.fill") }
                Spacer()
            }
            .buttonStyle(.plain)
            .font(.title3)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 144, alignment: .topLeading)
        .kestrelGlass(RoundedRectangle(cornerRadius: 34, style: .continuous))
    }

    private var focusModule: some View {
        Menu {
            Button("Off", systemImage: "xmark.circle") { withAnimation { os.focus = nil } }
            ForEach(KFocus.allCases) { focus in
                Button(focus.name, systemImage: focus.symbol) { withAnimation { os.focus = focus } }
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: os.focus?.symbol ?? "moon.fill")
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(os.focus?.color ?? .white.opacity(0.15)))
                Text(os.focus?.name ?? "Focus").font(.subheadline.weight(.semibold)).lineLimit(2)
                Text(os.focus == nil ? "Off" : "On").font(.caption).opacity(0.7)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 204, alignment: .topLeading)
            .padding(14)
        }
        .kestrelGlass(RoundedRectangle(cornerRadius: 30, style: .continuous), interactive: true)
    }

    private func isOn(_ control: KControl) -> Bool {
        switch control {
        case .flashlight: return os.flashlightOn
        case .darkMode: return appearance == 2
        case .lowPower: return KBattery.shared.lowPower
        case .music: return music.isPlaying
        case .exitButton: return KExitButton.isOn
        default: return false
        }
    }

    private func button(for control: KControl) -> some View {
        GlassCircleButton(symbol: control.symbol, size: 60, isOn: isOn(control), onTint: control == .flashlight ? .yellow : accentColor) {
            run(control)
        }
        .accessibilityLabel(control.name)
    }

    private func run(_ control: KControl) {
        KDevice.tap()
        switch control {
        case .flashlight: withAnimation(.snappy) { os.flashlightOn.toggle() }
        case .darkMode: withAnimation { appearance = appearance == 2 ? 1 : 2 }
        case .textSize: textSize = (textSize + 1) % KTextSize.names.count
        case .music: music.toggle()
        case .exitButton: KExitButton.isOn.toggle(); os.objectWillChange.send()
        case .timer: openApp(.clock, "timer")
        case .stopwatch: openApp(.clock, "stopwatch")
        case .alarm: openApp(.clock, "alarm")
        case .calculator: openApp(.calculator, nil)
        case .camera: openApp(.camera, nil)
        case .quickNote: openApp(.notes, "new")
        case .quickReminder: openApp(.reminders, "new")
        case .voiceMemo: openApp(.memos, "record")
        case .translate: openApp(.translate, nil)
        case .assistant: openApp(.assistant, nil)
        case .screenTime: openApp(.settings, "screentime")
        case .lowPower: openApp(.settings, "battery")
        case .wallpaper: openApp(.settings, "wallpaper")
        case .perch: openApp(.perch, nil)
        case .lock: os.lock()
        case .spotlight:
            os.toggleControlCenter(false)
            os.toggleSearch(true)
        case .windows:
            os.toggleControlCenter(false)
            os.toggleExpose()
        }
    }

    private func openApp(_ app: AppID, _ payload: String?) {
        os.toggleControlCenter(false)
        os.open(app, payload: payload, newWindow: payload != nil)
    }
}

/// Add, remove and reorder Control Center's buttons.
@available(iOS 26.0, *)
struct KControlEditor: View {
    @Binding var controls: [KControl]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Included") {
                    ForEach(controls) { control in
                        Label(control.name, systemImage: control.symbol)
                    }
                    .onDelete { controls.remove(atOffsets: $0) }
                    .onMove { controls.move(fromOffsets: $0, toOffset: $1) }
                }
                Section("More Controls") {
                    ForEach(KControl.allCases.filter { !controls.contains($0) }) { control in
                        Button {
                            withAnimation { controls.append(control) }
                        } label: {
                            Label {
                                Text(control.name).foregroundStyle(.primary)
                            } icon: {
                                Image(systemName: "plus.circle.fill").foregroundStyle(.green)
                            }
                        }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Control Center")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        KControlCenterLayout.save(controls)
                        dismiss()
                    }
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

/// A tall glass slider, like brightness and volume.
@available(iOS 26.0, *)
struct GlassSlider: View {
    @Binding var value: Double
    let symbol: String
    var minimum: Double = 0

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height
            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(.white.opacity(0.9))
                    .frame(height: height * value)
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(value > 0.2 ? Color.black.opacity(0.7) : Color.white)
                    .padding(.bottom, 16)
            }
            .frame(width: geo.size.width, height: height, alignment: .bottom)
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let fraction = 1 - drag.location.y / max(height, 1)
                        value = min(1, max(minimum, fraction))
                    }
            )
        }
        .frame(width: 72, height: 204)
        .kestrelGlass(RoundedRectangle(cornerRadius: 30, style: .continuous), interactive: true)
    }
}
