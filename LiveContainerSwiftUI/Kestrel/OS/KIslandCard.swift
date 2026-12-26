import SwiftUI

/// The open island: controls for the activity, or shortcuts when nothing is
/// going on.
@available(iOS 26.0, *)
struct KIslandCard: View {
    let activity: KIslandActivity?
    let touched: () -> Void
    let close: () -> Void

    @EnvironmentObject private var os: OSState
    @ObservedObject private var timers = KTimers.shared
    @ObservedObject private var battery = KBattery.shared
    @ObservedObject private var music = KMusicPlayer.shared
    @ObservedObject private var notes = KNotificationStore.shared
    @ObservedObject private var recorder = KRecorder.shared
    @ObservedObject private var queue = KSignQueue.shared
    @Environment(AppLaunchCoordinator.self) private var installer

    var body: some View {
        switch activity {
        case nil: shortcuts
        case .notification: if let note = notes.banner { KNoteRow(note: note, compact: true) }
        case .installing: installing
        case .charging: charging
        case .recording:
            row("Recording", "waveform", .red, clock: { recorder.started.map { Date.now.timeIntervalSince($0) } }) {
                button("Stop", "stop.fill", tint: .red) { recorder.toggleRecording() }
            }
        case .timer:
            row("Timer", "timer", .orange, roundsUp: true, clock: { timers.timerLeft(at: .now) }) {
                button(timers.timerEnds == nil ? "Resume" : "Pause", timers.timerEnds == nil ? "play.fill" : "pause.fill", tint: .orange) { timers.toggleTimer() }
                button("Cancel", "xmark") { timers.cancelTimer() }
            }
        case .stopwatch:
            row("Stopwatch", "stopwatch.fill", .yellow, clock: { timers.stopwatchTime(at: .now) }) {
                button("Lap", "flag.fill") { timers.lapOrReset() }
                button("Stop", "stop.fill", tint: .red) { timers.toggleStopwatch() }
            }
        case .focusTimer:
            row(timers.onBreak ? "Break" : "Focus", "brain.head.profile", .orange, roundsUp: true, clock: { timers.focusLeft(at: .now) }) {
                button("Pause", "pause.fill", tint: .orange) { timers.toggleFocus() }
                button("Skip", "forward.fill") { timers.skipFocus() }
            }
        case .music: nowPlaying
        }
    }

    // MARK: Nothing going on

    private var shortcuts: some View {
        VStack(spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                TimelineView(.everyMinute) { context in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.date, style: .time).font(.title.weight(.semibold)).monospacedDigit()
                        Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day()).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Label("\(battery.percent)%", systemImage: battery.symbol).font(.subheadline.weight(.semibold))
            }
            HStack {
                shortcut("Controls", "switch.2") { os.toggleControlCenter(true) }
                shortcut("Alerts", "bell.fill") { os.toggleNotificationCenter(true) }
                shortcut("Search", "magnifyingglass") { os.toggleSearch(true) }
                shortcut("Library", "square.grid.3x3.square") { os.toggleAppLibrary(true) }
                shortcut("Windows", "rectangle.3.group") { os.toggleExpose() }
            }
        }
    }

    private func shortcut(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            KDevice.tap()
            close()
            action()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .frame(width: 46, height: 46)
                    .background(.white.opacity(0.14), in: .circle)
                Text(title).font(.caption2).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Activities

    private var installing: some View {
        let running = queue.jobs.first { $0.state == .running }
        let left = queue.pending.count
        return HStack(spacing: 14) {
            KIslandRing(value: running == nil ? Double(installer.installProgress) : queue.progress, color: .cyan)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(running?.name ?? installer.installingName ?? "Installing").font(.headline).lineLimit(1)
                Text(left > 1 ? "Signing, \(left - 1) more to go" : "Installing and signing").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            button("Open Kestrel Sign", "arrow.up.forward") {
                close()
                os.open(.sign)
            }
        }
    }

    private var charging: some View {
        HStack(spacing: 14) {
            KIslandRing(value: Double(battery.percent) / 100, color: .green).frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("Charging, \(battery.percent)%").font(.headline)
                if let minutes = battery.minutesToFull { Text("About \(minutes) minutes to full").font(.subheadline).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
        }
    }

    private func row(_ title: String, _ symbol: String, _ color: Color, roundsUp: Bool = false,
                     clock: @escaping @MainActor () -> TimeInterval?, @ViewBuilder buttons: () -> some View) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(color)
                KIslandClock(color: .white, roundsUp: roundsUp, time: clock)
                    .font(.system(.largeTitle, design: .rounded, weight: .medium))
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
            buttons()
        }
    }

    private var nowPlaying: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                KArtwork(track: music.current, size: 54)
                VStack(alignment: .leading, spacing: 2) {
                    Text(music.current?.title ?? "").font(.headline).lineLimit(1)
                    Text(music.current?.artist ?? "").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                KIslandBars(active: music.isPlaying)
            }
            Slider(value: Binding(get: { min(1, max(0, music.progress)) }, set: { music.seek(to: $0); touched() }))
                .tint(.white)
                .accessibilityLabel("Position in the song")
            HStack(spacing: 28) {
                button("Previous", "backward.fill") { music.previous() }
                button(music.isPlaying ? "Pause" : "Play", music.isPlaying ? "pause.fill" : "play.fill", tint: .white) { music.toggle() }
                button("Next", "forward.fill") { music.next() }
            }
        }
    }

    private func button(_ title: String, _ symbol: String, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button {
            KDevice.tap()
            touched()
            action()
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(tint == nil || tint == .white ? (tint == nil ? Color.white : .black) : .white)
                .frame(width: 48, height: 48)
                .background(tint ?? .white.opacity(0.16), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(PressableStyle())
    }
}
