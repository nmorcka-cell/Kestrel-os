import SwiftUI

/// Where the closed island sits, measured from the very top of the screen.
/// It stays in the status bar row, so it never covers a window's title bar.
/// `LCHomeButtonViewController.m` uses the same numbers inside apps.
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

/// Kestrel Island inside Kestrel OS: a black pill at the top of the screen
/// that shows what's going on (music, charging, a new notification) and
/// opens up when you tap it. Kestrel's own design.
@available(iOS 26.0, *)
struct KestrelIslandView: View {
    static let enabledKey = "os.islandHome"

    @EnvironmentObject private var os: OSState
    @ObservedObject private var music = KMusicPlayer.shared
    @ObservedObject private var battery = KBattery.shared
    @ObservedObject private var notes = KNotificationStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    @State private var chargeFlash = false
    /// Counts touches, so the island stays open while it is being used.
    @State private var touches = 0

    private enum Activity { case music, charging, notification, idle }

    private struct OpenState: Hashable {
        let expanded: Bool
        let touches: Int
    }

    private var activity: Activity {
        if notes.banner != nil { return .notification }
        if chargeFlash { return .charging }
        // Paused music leaves the closed island, but keeps its controls
        // while the island is open.
        if music.current != nil && (music.isPlaying || expanded) { return .music }
        return .idle
    }

    /// Whether the island shows its large form.
    private var isOpen: Bool { expanded || activity == .notification }

    private var spring: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.8)
    }

    private var place: KIslandPlace { KIslandPlace(safeTop: os.safeTop) }

    private var width: Double {
        let room = os.screenFrame.width > 0 ? os.screenFrame.width - 24 : 340
        if isOpen { return min(activity == .notification ? 400 : 360, room) }
        return activity == .idle ? 126 : min(220, room)
    }

    var body: some View {
        island
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .offset(y: place.top - os.safeTop)
            .animation(spring, value: activity)
            .animation(spring, value: expanded)
            .onChange(of: battery.isCharging) { _, charging in
                chargeFlash = charging
            }
            .task(id: chargeFlash) {
                guard chargeFlash else { return }
                try? await Task.sleep(for: .seconds(3))
                if !Task.isCancelled { chargeFlash = false }
            }
            .task(id: OpenState(expanded: expanded, touches: touches)) {
                guard expanded else { return }
                try? await Task.sleep(for: .seconds(7))
                if !Task.isCancelled { expanded = false }
            }
    }

    private var island: some View {
        let shape = RoundedRectangle(cornerRadius: isOpen ? 30 : place.height / 2, style: .continuous)
        return content
            .foregroundStyle(.white)
            .padding(.horizontal, isOpen ? 18 : 12)
            .padding(.vertical, isOpen ? 14 : 0)
            .frame(width: width)
            .frame(minHeight: place.height, maxHeight: isOpen ? nil : place.height)
            .fixedSize(horizontal: false, vertical: true)
            .background(.black, in: shape)
            .clipShape(shape)
            .shadow(color: .black.opacity(isOpen ? 0.35 : 0), radius: 16, y: 6)
            .contentShape(shape)
            .onTapGesture(perform: tapped)
            .onLongPressGesture(minimumDuration: 0.5) {
                KDevice.tap(.medium)
                expanded = false
                os.toggleControlCenter(true)
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 12).onEnded { value in
                    if value.translation.height < -12 { close() }
                }
            )
            .accessibilityElement(children: isOpen ? .contain : .ignore)
            .accessibilityLabel("Kestrel Island")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, tapped)
            .accessibilityAction(named: "Control Center") { os.toggleControlCenter(true) }
    }

    private func tapped() {
        KDevice.tap()
        if let note = notes.banner {
            notes.dismissBanner()
            if let app = note.appID { os.open(app) }
        } else {
            expanded.toggle()
        }
    }

    private func close() {
        if notes.banner != nil { notes.dismissBanner() }
        expanded = false
    }

    @ViewBuilder private var content: some View {
        switch activity {
        case .idle:
            if expanded {
                HStack {
                    Image(systemName: "bird.fill")
                    TimelineView(.everyMinute) { context in
                        Text(context.date, style: .time).font(.headline)
                    }
                    Spacer()
                    Label("\(battery.percent)%", systemImage: battery.symbol).font(.subheadline)
                }
            } else {
                Color.clear
            }
        case .charging:
            HStack {
                Text("Charging")
                Spacer()
                Label("\(battery.percent)%", systemImage: "bolt.fill").foregroundStyle(.green)
            }
            .font(isOpen ? .headline : .footnote.weight(.semibold))
            .lineLimit(1)
        case .notification:
            if let note = notes.banner {
                KNoteRow(note: note, compact: true)
            }
        case .music:
            if expanded {
                openMusic
            } else {
                HStack {
                    Image(systemName: "music.note").font(.footnote.weight(.semibold)).foregroundStyle(.pink)
                    Spacer()
                    KIslandBars(active: music.isPlaying)
                }
            }
        }
    }

    private var openMusic: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "music.note").font(.title2).frame(width: 44, height: 44)
                    .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading) {
                    Text(music.current?.title ?? "").font(.headline).lineLimit(1)
                    Text(music.current?.artist ?? "").font(.caption).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                }
                Spacer()
            }
            ProgressView(value: min(1, max(0, music.progress))).tint(.white)
            HStack(spacing: 24) {
                control("Previous", "backward.fill") { music.previous() }
                control(music.isPlaying ? "Pause" : "Play", music.isPlaying ? "pause.fill" : "play.fill") { music.toggle() }
                control("Next", "forward.fill") { music.next() }
            }
        }
    }

    private func control(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            touches += 1
            action()
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title2)
                .frame(width: 56, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Little moving bars while music plays.
@available(iOS 26.0, *)
struct KIslandBars: View {
    let active: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.15, paused: !active)) { ctx in
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    let t = ctx.date.timeIntervalSinceReferenceDate * 6 + Double(i) * 1.3
                    Capsule().fill(.pink).frame(width: 3, height: active ? 6 + abs(sin(t)) * 10 : 4)
                }
            }
        }
        .frame(height: 18)
    }
}
