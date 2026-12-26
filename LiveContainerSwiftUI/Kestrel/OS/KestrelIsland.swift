import SwiftUI

/// Kestrel Island inside Kestrel OS: a black pill at the top of the screen
/// that shows what's going on (music, charging, a running Focus Timer, a new
/// notification) and opens up when you tap it. Kestrel's own design.
@available(iOS 26.0, *)
struct KestrelIslandView: View {
    @EnvironmentObject private var os: OSState
    @ObservedObject private var music = KMusicPlayer.shared
    @ObservedObject private var battery = KBattery.shared
    @ObservedObject private var notes = KNotificationStore.shared
    @AppStorage("os.islandHome") private var enabled = true
    @State private var expanded = false
    @State private var chargeFlash = false

    private enum Activity { case music, charging, notification, idle }

    private var activity: Activity {
        if notes.banner != nil { return .notification }
        if chargeFlash { return .charging }
        if music.current != nil { return .music }
        return .idle
    }

    var body: some View {
        if enabled {
            VStack {
                island
                    .onTapGesture {
                        KDevice.tap()
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) { expanded.toggle() }
                    }
                    .onLongPressGesture(minimumDuration: 0.5) {
                        KDevice.tap(.medium)
                        withAnimation(.spring) { expanded = false }
                        os.toggleControlCenter(true)
                    }
                Spacer()
            }
            .padding(.top, 6)
            .onChange(of: battery.isCharging) { _, charging in
                guard charging else { return }
                withAnimation(.spring) { chargeFlash = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { withAnimation(.spring) { chargeFlash = false } }
            }
        }
    }

    private var size: CGSize {
        if expanded { return CGSize(width: 360, height: activity == .music ? 150 : 84) }
        switch activity {
        case .idle: return CGSize(width: 120, height: 34)
        case .notification: return CGSize(width: 300, height: 40)
        default: return CGSize(width: 230, height: 36)
        }
    }

    private var island: some View {
        ZStack {
            RoundedRectangle(cornerRadius: expanded ? 36 : 22, style: .continuous)
                .fill(.black)
                .shadow(color: .black.opacity(expanded ? 0.35 : 0), radius: 16, y: 6)
            content
                .padding(.horizontal, expanded ? 20 : 12)
                .foregroundStyle(.white)
        }
        .frame(width: size.width, height: size.height)
        .animation(.spring(response: 0.42, dampingFraction: 0.78), value: activity)
        .animation(.spring(response: 0.42, dampingFraction: 0.78), value: expanded)
    }

    @ViewBuilder private var content: some View {
        switch activity {
        case .idle:
            if expanded {
                HStack {
                    Image(systemName: "bird.fill")
                    Text(Date(), style: .time).font(.headline)
                    Spacer()
                    Label("\(battery.percent)%", systemImage: battery.symbol).font(.subheadline)
                }
            } else {
                Color.clear
            }
        case .charging:
            HStack {
                Text("Charging").font(.subheadline.weight(.semibold))
                Spacer()
                Label("\(battery.percent)%", systemImage: "bolt.fill").foregroundStyle(.green).font(.subheadline.weight(.semibold))
            }
        case .notification:
            HStack(spacing: 8) {
                Image(systemName: "bell.fill").foregroundStyle(.orange)
                Text(notes.banner?.title ?? "").font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
            }
        case .music:
            if expanded {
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
                    ProgressView(value: music.progress).tint(.white)
                    HStack(spacing: 40) {
                        Button { music.previous() } label: { Image(systemName: "backward.fill") }
                        Button { music.toggle() } label: { Image(systemName: music.isPlaying ? "pause.fill" : "play.fill").font(.title2) }
                        Button { music.next() } label: { Image(systemName: "forward.fill") }
                    }
                    .buttonStyle(.plain)
                }
            } else {
                HStack {
                    Image(systemName: "music.note").foregroundStyle(.pink)
                    Spacer()
                    KIslandBars(active: music.isPlaying)
                }
            }
        }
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
