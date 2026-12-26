import SwiftUI

/// Something Kestrel Island can show, the most urgent first.
@available(iOS 26.0, *)
enum KIslandActivity: Hashable {
    case notification, installing, charging, recording, timer, stopwatch, focusTimer, music

    /// What is going on now, in order. The island shows the first one, and
    /// the second in a small bubble beside it.
    @MainActor
    static func current(isCharging: Bool) -> [KIslandActivity] {
        let timers = KTimers.shared
        var list: [KIslandActivity] = []
        if KNotificationStore.shared.banner != nil { list.append(.notification) }
        if KSignQueue.shared.installer?.isInstalling == true || KSignQueue.shared.isRunning { list.append(.installing) }
        if isCharging { list.append(.charging) }
        if KRecorder.shared.recording { list.append(.recording) }
        if timers.hasTimer { list.append(.timer) }
        if timers.stopwatchStart != nil { list.append(.stopwatch) }
        if timers.focusEnds != nil { list.append(.focusTimer) }
        if KMusicPlayer.shared.isPlaying { list.append(.music) }
        return list
    }

    var symbol: String {
        switch self {
        case .notification: "bell.fill"
        case .installing: "arrow.down.app.fill"
        case .charging: "bolt.fill"
        case .recording: "waveform"
        case .timer: "timer"
        case .stopwatch: "stopwatch.fill"
        case .focusTimer: "brain.head.profile"
        case .music: "music.note"
        }
    }

    var color: Color {
        switch self {
        case .notification, .timer, .focusTimer: .orange
        case .installing: .cyan
        case .charging: .green
        case .recording: .red
        case .stopwatch: .yellow
        case .music: .pink
        }
    }
}

/// Where the closed island sits, measured from the very top of the screen.
/// It stays in the status bar row, so it never covers a window's title bar.
/// `LCKestrelIslandView.m` uses the same numbers inside apps.
struct KIslandPlace {
    let top: Double
    let height: Double

    init(safeTop: Double) {
        if safeTop >= 51 {
            // An iPhone with its own island: sit exactly over it.
            top = 11
            height = 37
        } else if safeTop >= 44 {
            // An iPhone with a notch: sit just under it.
            top = safeTop + 2
            height = 30
        } else {
            height = min(28, max(24, safeTop - 4))
            top = max(2, (safeTop - height) / 2)
        }
    }

    /// How far below the safe area's top edge the closed island ends.
    static func overhang(safeTop: Double) -> Double {
        let place = KIslandPlace(safeTop: safeTop)
        return max(0, place.top + place.height - safeTop)
    }
}
