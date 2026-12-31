// Modified for Kestrel OS V2 on 2026-12-31.
import SwiftUI

/// The Clock app's timer and stopwatch and the Toolbox focus timer. They
/// live here, not in their windows, so they go on when a window closes and
/// Kestrel Island can show them.
@available(iOS 26.0, *)
@MainActor
final class KTimers: ObservableObject {
    static let shared = KTimers()

    // MARK: Timer

    @Published private(set) var timerEnds: Date?
    @Published private(set) var timerPaused: TimeInterval?
    @Published private(set) var timerLength: TimeInterval = 300
    private var timerWait: Task<Void, Never>?
    private let alertID = "timer.kestrel"

    var hasTimer: Bool { timerEnds != nil || timerPaused != nil }

    func timerLeft(at date: Date) -> TimeInterval? {
        timerEnds.map { max(0, $0.timeIntervalSince(date)) } ?? timerPaused
    }

    func startTimer(_ length: TimeInterval) {
        guard length > 0 else { return }
        timerLength = length
        run(for: length)
    }

    func toggleTimer() {
        if let ends = timerEnds {
            timerPaused = max(0, ends.timeIntervalSinceNow)
            timerEnds = nil
            timerWait?.cancel()
            KLocalAlerts.cancel(id: alertID)
        } else if let left = timerPaused {
            run(for: left)
        }
    }

    func cancelTimer() {
        timerWait?.cancel()
        KLocalAlerts.cancel(id: alertID)
        timerEnds = nil
        timerPaused = nil
    }

    private func run(for length: TimeInterval) {
        let ends = Date.now.addingTimeInterval(length)
        timerPaused = nil
        timerEnds = ends
        KLocalAlerts.schedule(id: alertID, title: "Timer", body: "Your timer is done.", at: ends)
        timerWait?.cancel()
        timerWait = Task {
            // Checked again and again, since sleep stops while Kestrel does.
            while !Task.isCancelled, let ends = timerEnds, ends > .now {
                try? await Task.sleep(for: .seconds(min(1, max(0.05, ends.timeIntervalSinceNow))))
            }
            guard !Task.isCancelled, timerEnds != nil else { return }
            timerEnds = nil
            KNotificationStore.shared.post(.clock, title: "Timer", body: "Your timer is done.")
        }
    }

    // MARK: Stopwatch

    @Published private(set) var stopwatchStart: Date?
    @Published private(set) var stopwatchStored: TimeInterval = 0
    @Published private(set) var laps: [TimeInterval] = []

    func stopwatchTime(at date: Date) -> TimeInterval {
        stopwatchStored + (stopwatchStart.map { date.timeIntervalSince($0) } ?? 0)
    }

    func toggleStopwatch() {
        if let start = stopwatchStart {
            stopwatchStored += Date.now.timeIntervalSince(start)
            stopwatchStart = nil
        } else {
            stopwatchStart = .now
        }
    }

    func lapOrReset() {
        if stopwatchStart == nil {
            stopwatchStored = 0
            laps = []
        } else {
            laps.insert(stopwatchTime(at: .now), at: 0)
        }
    }

    // MARK: Focus timer

    @Published private(set) var focusEnds: Date?
    @Published private(set) var focusPaused: TimeInterval?
    @Published private(set) var onBreak = false
    private var focusWait: Task<Void, Never>?

    private func minutes(_ key: String, _ usual: Int) -> Int { UserDefaults.standard.object(forKey: key) as? Int ?? usual }
    var focusLength: TimeInterval {
        Double(onBreak ? minutes("tool.focus.break", 5) : minutes("tool.focus.work", 25)) * 60
    }

    func focusLeft(at date: Date) -> TimeInterval {
        focusEnds.map { max(0, $0.timeIntervalSince(date)) } ?? focusPaused ?? focusLength
    }

    func toggleFocus() {
        if let ends = focusEnds {
            focusPaused = max(0, ends.timeIntervalSinceNow)
            focusEnds = nil
            focusWait?.cancel()
        } else {
            runFocus(for: focusPaused ?? focusLength)
        }
    }

    func resetFocus() {
        focusWait?.cancel()
        focusEnds = nil
        focusPaused = nil
        onBreak = false
    }

    /// Ends this part and starts the next, as when its time is up.
    func skipFocus() { advanceFocus(completed: false) }

    private func advanceFocus(completed: Bool) {
        let d = UserDefaults.standard
        if completed && !onBreak { d.set(d.integer(forKey: "tool.focus.done") + 1, forKey: "tool.focus.done") }
        onBreak.toggle()
        let wasRunning = focusEnds != nil
        focusEnds = nil
        focusPaused = nil
        KDevice.tap()
        KNotificationStore.shared.post(.focusRoom, title: onBreak ? "Time for a break" : "Back to focus",
                                       body: onBreak ? "Take \(minutes("tool.focus.break", 5)) minutes." : "Next \(minutes("tool.focus.work", 25))-minute session.")
        if wasRunning { runFocus(for: focusLength) }
    }

    private func runFocus(for length: TimeInterval) {
        focusPaused = nil
        focusEnds = Date.now.addingTimeInterval(length)
        focusWait?.cancel()
        focusWait = Task {
            while !Task.isCancelled, let ends = focusEnds, ends > .now {
                try? await Task.sleep(for: .seconds(min(1, max(0.05, ends.timeIntervalSinceNow))))
            }
            guard !Task.isCancelled, focusEnds != nil else { return }
            advanceFocus(completed: true)
        }
    }
}
