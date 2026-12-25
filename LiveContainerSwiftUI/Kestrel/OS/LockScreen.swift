import SwiftUI

@available(iOS 26.0, *)
struct LockNote: Identifiable, Equatable {
    let id: Int
    let app: String
    let symbol: String
    let title: String
    let message: String
}

@available(iOS 26.0, *)
struct LockScreen: View {
    @EnvironmentObject private var os: OSState
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @AppStorage(SettingsKey.deviceName) private var deviceName = "Kestrel"
    @AppStorage(SettingsKey.lockClock) private var lockClock = 0
    @State private var drag: CGFloat = 0
    @State private var notes: [LockNote] = []
    @State private var loadedNotes = false

    private var clockStyle: LockClockStyle { LockClockStyle(rawValue: lockClock) ?? .frosted }

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()

            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 0) {
                    Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.title3.weight(.semibold))
                    LockClockText(text: TimeText.time(context.date, use24h: use24h),
                                  size: notes.isEmpty ? 190 : 124,
                                  style: clockStyle)
                }
                .foregroundStyle(.white)
            }
            .padding(.top, notes.isEmpty ? 64 : 34)
            .padding(.horizontal, 20)

            LockWidgets()
                .padding(.top, 6)

            GlassEffectContainer(spacing: 12) {
                VStack(spacing: 10) {
                    ForEach(notes) { note in
                        NotificationCard(note: note,
                                         onDismiss: { dismiss(note) },
                                         onSwipeUp: { os.unlock() })
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                    if notes.count > 1 {
                        Button {
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { notes.removeAll() }
                        } label: {
                            Label("Clear All", systemImage: "xmark")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .kestrelGlass(Capsule(), interactive: true)
                        .transition(.opacity)
                    }
                }
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 24)
            .padding(.top, 22)

            Spacer(minLength: 12)

            HStack {
                GlassCircleButton(symbol: "pencil.tip", size: 56) {
                    os.unlock()
                    os.open(.sketch)
                }
                .accessibilityLabel("Open Sketch")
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
                GlassCircleButton(symbol: "timer", size: 56) {
                    os.unlock()
                    os.open(.clock)
                }
                .accessibilityLabel("Open Clock")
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
                    } else {
                        withAnimation(.spring()) { drag = 0 }
                    }
                }
        )
        .onAppear {
            guard !loadedNotes else { return }
            loadedNotes = true
            notes = [
                LockNote(id: 1, app: "KESTREL OS", symbol: "sparkles", title: "Kestrel OS 2.0 is here",
                         message: "Hi \(deviceName) owner! Everything is made of Liquid Glass now."),
                LockNote(id: 2, app: "CONTROL CENTER", symbol: "switch.2", title: "Pull down from the top",
                         message: "Swipe down from the top edge to open the new glass Control Center."),
                LockNote(id: 3, app: "TIPS", symbol: "hand.draw", title: "Swipe a notification left",
                         message: "Clear notifications and the clock grows to fill the screen.")
            ]
        }
    }

    private func dismiss(_ note: LockNote) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
            notes.removeAll { $0.id == note.id }
        }
    }
}

/// The big lock screen clock, which grows when there are no notifications.
@available(iOS 26.0, *)
struct LockClockText: View {
    let text: String
    let size: CGFloat
    let style: LockClockStyle

    var body: some View {
        let base = Text(text)
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .contentTransition(.numericText())
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: size)

        if style == .frosted {
            base
                .foregroundStyle(
                    LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.55)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .blendMode(.plusLighter)
                .shadow(color: .white.opacity(0.35), radius: 1, y: -1)
                .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
        } else {
            base
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.2), radius: 6)
        }
    }
}

/// Small glass widgets under the lock screen clock.
@available(iOS 26.0, *)
struct LockWidgets: View {
    @AppStorage("app.weather.city") private var cityIndex = 0
    @AppStorage("app.checklist") private var stored = Data()

    var body: some View {
        let city = WeatherData.cities[max(0, min(cityIndex, WeatherData.cities.count - 1))]
        let now = WeatherData.current(for: city)
        let items = (try? JSONDecoder().decode([ChecklistItem].self, from: stored)) ?? []
        let left = items.filter { !$0.done }.count

        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                pill(symbol: now.symbol, text: "\(now.temp)°", multicolor: true)
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    pill(symbol: "battery.75percent", text: "\(Int(FakeBattery.level(at: context.date) * 100))%", multicolor: false)
                }
                if !items.isEmpty {
                    pill(symbol: "checklist", text: "\(left) left", multicolor: false)
                }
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

@available(iOS 26.0, *)
struct NotificationCard: View {
    let note: LockNote
    let onDismiss: () -> Void
    let onSwipeUp: () -> Void
    @State var offset: CGFloat = 0

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                KestrelLogo(size: 38)
                Image(systemName: note.symbol)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(Color.black.opacity(0.55)))
                    .offset(x: 14, y: 14)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(note.app).font(.caption2.weight(.bold)).opacity(0.7)
                    Spacer()
                    Text("now").font(.caption2).opacity(0.7)
                }
                Text(note.title).font(.subheadline.weight(.semibold))
                Text(note.message).font(.subheadline).opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .kestrelGlass(RoundedRectangle(cornerRadius: 24, style: .continuous), interactive: true)
        .offset(x: offset)
        .opacity(1 - Double(min(abs(offset), 200)) / 300)
        .gesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    if abs(value.translation.width) > abs(value.translation.height) {
                        offset = min(40, value.translation.width)
                    }
                }
                .onEnded { value in
                    if value.translation.width < -90 || value.predictedEndTranslation.width < -220 {
                        withAnimation(.easeOut(duration: 0.2)) { offset = -600 }
                        onDismiss()
                    } else if value.translation.height < -100 {
                        onSwipeUp()
                    } else {
                        withAnimation(.spring()) { offset = 0 }
                    }
                }
        )
        .accessibilityAction(named: "Clear") { onDismiss() }
    }
}
