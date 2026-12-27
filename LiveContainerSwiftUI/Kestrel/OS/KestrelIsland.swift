import SwiftUI

/// Kestrel Island inside Kestrel OS: a black pill at the top of the screen
/// that follows what's going on. Tap it to open it, swipe it up to close it,
/// hold it for Control Center. A second activity waits in a small bubble.
/// Kestrel's own design.
@available(iOS 26.0, *)
struct KestrelIslandView: View {
    static let enabledKey = "os.islandHome"

    @EnvironmentObject private var os: OSState
    @ObservedObject private var music = KMusicPlayer.shared
    @ObservedObject private var battery = KBattery.shared
    @ObservedObject private var notes = KNotificationStore.shared
    @ObservedObject private var timers = KTimers.shared
    @ObservedObject private var recorder = KRecorder.shared
    @ObservedObject private var queue = KSignQueue.shared
    @ObservedObject private var colors = KPaletteStore.shared
    @Environment(AppLaunchCoordinator.self) private var installer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false
    @State private var picked: KIslandActivity?
    @State private var chargeFlash = false
    /// Counts touches, so the island stays open while it is being used.
    @State private var touches = 0
    @State private var pressed = false

    private struct OpenState: Hashable {
        let isExpanded: Bool
        let touches: Int
    }

    private var activities: [KIslandActivity] {
        // Read here so an install starting redraws the island.
        _ = installer.isInstalling
        return KIslandActivity.current(isCharging: chargeFlash)
    }

    private var spring: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.44, dampingFraction: 0.76)
    }

    private var place: KIslandPlace { KIslandPlace(safeTop: os.safeTop) }

    var body: some View {
        let all = activities
        // The one picked from the bubble, while it is still going on.
        let main = all.first == .notification ? .notification : picked.flatMap { all.contains($0) ? $0 : nil } ?? all.first
        let second = all.first { $0 != main }
        let isOpen = isExpanded || main == .notification

        HStack(alignment: .top, spacing: 8) {
            pill(main, isOpen: isOpen)
            if let second, !isOpen {
                bubble(second)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .offset(y: place.top - os.safeTop)
        .animation(spring, value: all)
        .animation(spring, value: isExpanded)
        .animation(spring, value: picked)
        .onChange(of: battery.isCharging) { _, charging in chargeFlash = charging }
        .task(id: chargeFlash) {
            guard chargeFlash else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { chargeFlash = false }
        }
        .task(id: OpenState(isExpanded: isExpanded, touches: touches)) {
            guard isExpanded else { return }
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { isExpanded = false }
        }
        .environment(\.colorScheme, .dark)
    }

    // MARK: Shapes

    private func width(_ activity: KIslandActivity?, isOpen: Bool) -> Double {
        let room = os.screenFrame.width > 0 ? os.screenFrame.width - 24 : 340
        if isOpen { return min(activity == .notification ? 410 : 380, room) }
        return activity == nil ? 126 : min(210, room - 60)
    }

    private func pill(_ activity: KIslandActivity?, isOpen: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: isOpen ? 34 : place.height / 2, style: .continuous)
        return Group {
            if isOpen {
                KIslandCard(activity: activity, touched: { touches += 1 }, close: close)
                    .padding(18)
                    .transition(.blurReplace)
            } else {
                KIslandCompact(activity: activity)
                    .padding(.horizontal, 12)
                    .frame(height: place.height)
                    .transition(.blurReplace)
            }
        }
        .foregroundStyle(.white)
        .frame(width: width(activity, isOpen: isOpen))
        .background(.black, in: shape)
        .clipShape(shape)
        .overlay { shape.strokeBorder(colors.palette.islandEdge?.color ?? .white.opacity(isOpen ? 0.14 : 0.08), lineWidth: colors.palette.islandEdge == nil ? 0.5 : 2) }
        .shadow(color: .black.opacity(isOpen ? 0.4 : 0), radius: 20, y: 8)
        .scaleEffect(pressed && !isOpen ? 1.06 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: pressed)
        .contentShape(shape)
        .onTapGesture { tapped(activity) }
        .onLongPressGesture(minimumDuration: 0.45) {
            KDevice.tap(.medium)
            isExpanded = false
            os.toggleControlCenter(true)
        } onPressingChanged: { pressed = $0 }
        .simultaneousGesture(
            DragGesture(minimumDistance: 12).onEnded { value in
                if value.translation.height < -12 {
                    close()
                } else if value.translation.height > 24 && !isOpen {
                    KDevice.tap()
                    isExpanded = true
                }
            }
        )
        .accessibilityElement(children: isOpen ? .contain : .combine)
        .accessibilityLabel(isOpen ? "Kestrel Island, open" : "Kestrel Island")
        .accessibilityAddTraits(isOpen ? [] : .isButton)
        .accessibilityAction(named: isOpen ? "Close" : "Open") { isOpen ? close() : tapped(activity) }
        .accessibilityAction(named: "Control Center") { os.toggleControlCenter(true) }
    }

    private func bubble(_ activity: KIslandActivity) -> some View {
        Button {
            KDevice.tap()
            picked = activity
        } label: {
            Image(systemName: activity.symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(activity.color)
                .frame(width: place.height, height: place.height)
                .background(.black, in: .circle)
                .contentShape(Rectangle().inset(by: -8))
        }
        .buttonStyle(PressableStyle())
        .transition(.scale(scale: 0.3, anchor: .leading).combined(with: .opacity))
        .accessibilityLabel("Show the other activity")
    }

    private func tapped(_ activity: KIslandActivity?) {
        KDevice.tap()
        if activity == .notification, let note = notes.banner {
            notes.dismissBanner()
            if let app = note.appID { os.open(app, payload: note.payload) }
        } else {
            isExpanded.toggle()
        }
    }

    private func close() {
        if notes.banner != nil { notes.dismissBanner() }
        isExpanded = false
    }
}

/// The closed island: the activity's symbol on one side and its live value
/// on the other.
@available(iOS 26.0, *)
struct KIslandCompact: View {
    let activity: KIslandActivity?
    @ObservedObject private var timers = KTimers.shared
    @ObservedObject private var battery = KBattery.shared
    @ObservedObject private var music = KMusicPlayer.shared
    @ObservedObject private var recorder = KRecorder.shared
    @Environment(AppLaunchCoordinator.self) private var installer

    var body: some View {
        if let activity {
            HStack(spacing: 6) {
                if activity == .music {
                    KArtwork(track: music.current, size: 18)
                } else {
                    Image(systemName: activity.symbol)
                        .foregroundStyle(activity.color)
                        .symbolEffect(.pulse, isActive: activity == .recording)
                }
                Spacer(minLength: 0)
                trailing(activity)
            }
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
        } else {
            // Asleep: a small mark, so it reads as something to tap.
            Capsule().fill(.white.opacity(0.22)).frame(width: 26, height: 3)
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func trailing(_ activity: KIslandActivity) -> some View {
        switch activity {
        case .notification: EmptyView()
        case .installing: KIslandRing(value: Double(installer.installProgress), color: activity.color).frame(width: 18, height: 18)
        case .charging: Text("\(battery.percent)%").foregroundStyle(.green)
        case .recording: KIslandClock(color: .red) { recorder.started.map { date in Date.now.timeIntervalSince(date) } }
        case .timer: KIslandClock(color: .orange, roundsUp: true) { timers.timerLeft(at: .now) }
        case .stopwatch: KIslandClock(color: .yellow) { timers.stopwatchTime(at: .now) }
        case .focusTimer: KIslandClock(color: .orange, roundsUp: true) { timers.focusLeft(at: .now) }
        case .music: KIslandBars(active: music.isPlaying)
        }
    }
}

/// A running time, read again twice a second.
@available(iOS 26.0, *)
struct KIslandClock: View {
    let color: Color
    var roundsUp = false
    let time: @MainActor () -> TimeInterval?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let value = time() ?? 0
            Text(TimeText.duration(roundsUp ? value.rounded(.up) : value, hundredths: false))
                .foregroundStyle(color)
                .contentTransition(.numericText())
        }
    }
}

/// A small progress ring.
@available(iOS 26.0, *)
struct KIslandRing: View {
    let value: Double
    let color: Color

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.2), lineWidth: 3)
            Circle()
                .trim(from: 0, to: min(1, max(0.02, value)))
                .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.smooth, value: value)
        }
        .padding(1.5)
        .accessibilityLabel("\(Int(value * 100)) percent")
    }
}

/// Little moving bars while music plays.
@available(iOS 26.0, *)
struct KIslandBars: View {
    let active: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !active)) { context in
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { index in
                    let time = context.date.timeIntervalSinceReferenceDate * 6 + Double(index) * 1.3
                    Capsule().fill(.pink).frame(width: 3, height: active ? 5 + abs(sin(time)) * 10 : 4)
                }
            }
        }
        .frame(height: 18)
        .accessibilityHidden(true)
    }
}
