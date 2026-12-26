import SwiftUI

/// One control, drawn for its size.
@available(iOS 26.0, *)
struct KTileView: View {
    let tile: KControlTile

    @EnvironmentObject private var os: OSState
    @ObservedObject private var music = KMusicPlayer.shared
    @ObservedObject private var colors = KPaletteStore.shared
    @ObservedObject private var loop = KLoopPlayer.shared
    @AppStorage(SettingsKey.accent) private var accent = 0
    // Read so the control redraws when its setting changes.
    @AppStorage(SettingsKey.appearance) private var appearance = 0
    @AppStorage(SettingsKey.textSize) private var textSize = 2
    @AppStorage(KTheme.animatedKey) private var isAnimated = false

    var body: some View {
        switch tile.control {
        case .connectivity: KConnectivityTile()
        case .nowPlaying: KNowPlayingTile(size: tile.size)
        case .brightness: GlassSlider(value: $os.brightness, symbol: "sun.max.fill", minimum: 0.05, title: "Brightness")
        case .volume: GlassSlider(value: $music.volume, symbol: music.volume < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill", title: "Volume")
        case .focus: focus
        default: button
        }
    }

    private var tint: Color? {
        guard KControlRunner.isOn(tile.control) else { return nil }
        switch tile.control {
        case .flashlight: return .yellow
        case .lowPower: return .green
        default: return Theme.accent(accent)
        }
    }

    private var button: some View {
        // Named here so a change to any of them draws the control again.
        let _ = (appearance, textSize, isAnimated)
        return Button { KControlRunner.run(tile.control) } label: {
            face(symbol: tile.control.symbol, title: tile.control.name, detail: KControlRunner.detail(tile.control))
        }
        .buttonStyle(PressableStyle())
        .kestrelGlass(shape, tint: tint, interactive: true)
        .accessibilityLabel(tile.control.name)
        .accessibilityValue(KControlRunner.detail(tile.control) ?? "")
    }

    private var focus: some View {
        Menu {
            Button("Off", systemImage: "xmark.circle") { withAnimation { os.focus = nil } }
            ForEach(KFocus.allCases) { focus in
                Button(focus.name, systemImage: focus.symbol) { withAnimation { os.focus = focus } }
            }
        } label: {
            face(symbol: os.focus?.symbol ?? "moon.fill", title: "Focus", detail: os.focus?.name ?? "Off")
        }
        .buttonStyle(.plain)
        .kestrelGlass(shape, tint: os.focus?.color, interactive: true)
        .accessibilityLabel("Focus")
        .accessibilityValue(os.focus?.name ?? "Off")
    }

    private var shape: AnyShape {
        tile.size == .small ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 30))
    }

    @ViewBuilder
    private func face(symbol: String, title: String, detail: String?) -> some View {
        if tile.size == .small {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.circle)
        } else {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2.weight(.semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold)).lineLimit(detail == nil ? 2 : 1)
                    if let detail { Text(detail).font(.caption).opacity(0.75).lineLimit(1) }
                }
                .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
    }
}

/// Kestrel OS's own status icons. An app can't change the real ones.
@available(iOS 26.0, *)
struct KConnectivityTile: View {
    @EnvironmentObject private var os: OSState
    @AppStorage(SettingsKey.accent) private var accent = 0

    var body: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow {
                button("Airplane icon, in Kestrel only", "airplane", os.airplaneOn, .orange) {
                    os.airplaneOn.toggle()
                    if os.airplaneOn {
                        os.wifiOn = false
                        os.bluetoothOn = false
                    }
                }
                button("Wi-Fi icon, in Kestrel only", "wifi", os.wifiOn, Theme.accent(accent)) { os.wifiOn.toggle() }
            }
            GridRow {
                button("Wireless icon, in Kestrel only", "dot.radiowaves.left.and.right", os.bluetoothOn, Theme.accent(accent)) { os.bluetoothOn.toggle() }
                button("Flashlight", "flashlight.on.fill", os.flashlightOn, .yellow) { os.flashlightOn.toggle() }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .kestrelGlass(RoundedRectangle(cornerRadius: 34, style: .continuous))
    }

    private func button(_ title: String, _ symbol: String, _ isOn: Bool, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button {
            KDevice.tap()
            withAnimation(.snappy, action)
        } label: {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isOn ? AnyShapeStyle(tint) : AnyShapeStyle(.white.opacity(0.14)), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Music, small enough for two columns or big with a scrubber.
@available(iOS 26.0, *)
struct KNowPlayingTile: View {
    let size: KTileSize
    @ObservedObject private var music = KMusicPlayer.shared

    var body: some View {
        Group {
            switch size {
            case .wide:
                HStack(spacing: 10) {
                    track(artwork: 40)
                    Spacer(minLength: 0)
                    playButton
                }
                .padding(.horizontal, 14)
            case .full:
                VStack(spacing: 14) {
                    track(artwork: 64)
                    ProgressView(value: min(1, max(0, music.progress))).tint(.white)
                    buttons(spacing: 44)
                }
                .padding(18)
            default:
                VStack(alignment: .leading, spacing: 8) {
                    track(artwork: 42)
                    Spacer(minLength: 0)
                    buttons(spacing: 6)
                }
                .padding(14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .kestrelGlass(RoundedRectangle(cornerRadius: size == .wide ? 30 : 34, style: .continuous))
    }

    private func track(artwork: Double) -> some View {
        Button { KControlRunner.run(.nowPlaying) } label: {
            HStack(spacing: 10) {
                KArtwork(track: music.current, size: artwork)
                VStack(alignment: .leading, spacing: 2) {
                    Text(music.current?.title ?? "Not Playing").font(.subheadline.weight(.semibold))
                    Text(music.current?.artist ?? "Music").font(.caption).opacity(0.7)
                }
                .lineLimit(1)
                if size == .full { Spacer(minLength: 0) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens Music")
    }

    private func buttons(spacing: Double) -> some View {
        HStack(spacing: spacing) {
            control("Previous", "backward.fill") { music.previous() }
            playButton
            control("Next", "forward.fill") { music.next() }
        }
        .frame(maxWidth: .infinity)
    }

    private var playButton: some View {
        control(music.isPlaying ? "Pause" : "Play", music.isPlaying ? "pause.fill" : "play.fill") { music.toggle() }
    }

    private func control(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title3)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}
