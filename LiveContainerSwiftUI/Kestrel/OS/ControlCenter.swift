import SwiftUI

/// A glass Control Center that slides down from the top edge.
@available(iOS 26.0, *)
struct ControlCenterView: View {
    @EnvironmentObject private var os: OSState
    @AppStorage(SettingsKey.appearance) private var appearance = 0
    @AppStorage(SettingsKey.accent) private var accent = 0
    @State private var drag: CGFloat = 0

    private var accentColor: Color { Theme.accent(accent) }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture { os.toggleControlCenter(false) }

            GlassEffectContainer(spacing: 14) {
                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        connectivity
                        nowPlaying
                    }
                    HStack(alignment: .top, spacing: 14) {
                        GlassSlider(value: $os.brightness, symbol: "sun.max.fill", minimum: 0.25)
                        GlassSlider(value: $os.volume, symbol: os.volume < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill", minimum: 0)
                        toggles
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 48)
            }
            .frame(maxWidth: 460)
            .offset(y: min(0, drag))
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { value in drag = value.translation.height }
                    .onEnded { value in
                        if value.translation.height < -80 || value.predictedEndTranslation.height < -200 {
                            os.toggleControlCenter(false)
                        }
                        withAnimation(.spring()) { drag = 0 }
                    }
            )
        }
        .environment(\.colorScheme, .dark)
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
                .accessibilityLabel("Airplane mode")
                GlassCircleButton(symbol: "wifi", size: 52, isOn: os.wifiOn, onTint: accentColor) {
                    withAnimation(.snappy) { os.wifiOn.toggle() }
                }
                .accessibilityLabel("Wi-Fi")
            }
            HStack(spacing: 12) {
                GlassCircleButton(symbol: "dot.radiowaves.left.and.right", size: 52, isOn: os.bluetoothOn, onTint: accentColor) {
                    withAnimation(.snappy) { os.bluetoothOn.toggle() }
                }
                .accessibilityLabel("Wireless")
                GlassCircleButton(symbol: "moon.fill", size: 52, isOn: os.focusOn, onTint: .indigo) {
                    withAnimation(.snappy) { os.focusOn.toggle() }
                }
                .accessibilityLabel("Focus")
            }
        }
        .padding(14)
        .kestrelGlass(RoundedRectangle(cornerRadius: 34, style: .continuous))
    }

    private var nowPlaying: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: [accentColor, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 44, height: 44)
                    .overlay(Image(systemName: "waveform").foregroundStyle(.white))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kestrel Radio").font(.subheadline.weight(.semibold))
                    Text(os.radioPlaying ? "Playing" : "Paused").font(.caption).opacity(0.7)
                }
                .lineLimit(1)
            }
            HStack(spacing: 0) {
                Spacer()
                Image(systemName: "backward.fill")
                Spacer()
                Button {
                    withAnimation(.snappy) { os.radioPlaying.toggle() }
                } label: {
                    Image(systemName: os.radioPlaying ? "pause.fill" : "play.fill")
                        .font(.title2)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(os.radioPlaying ? "Pause" : "Play")
                Spacer()
                Image(systemName: "forward.fill")
                Spacer()
            }
            .font(.title3)
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 144, alignment: .topLeading)
        .kestrelGlass(RoundedRectangle(cornerRadius: 34, style: .continuous))
    }

    private var toggles: some View {
        let columns = [GridItem(.fixed(60), spacing: 12), GridItem(.fixed(60), spacing: 12)]
        return LazyVGrid(columns: columns, spacing: 12) {
            GlassCircleButton(symbol: "flashlight.on.fill", isOn: os.flashlightOn, onTint: .yellow) {
                withAnimation(.snappy) { os.flashlightOn.toggle() }
            }
            .accessibilityLabel("Flashlight")
            GlassCircleButton(symbol: "circle.lefthalf.filled", isOn: appearance == 2, onTint: accentColor) {
                withAnimation { appearance = appearance == 2 ? 1 : 2 }
            }
            .accessibilityLabel("Dark mode")
            GlassCircleButton(symbol: "square.stack.3d.up.fill") {
                os.toggleControlCenter(false)
                os.open(.apps)
            }
            .accessibilityLabel("Apps")
            GlassCircleButton(symbol: "puzzlepiece.extension.fill") {
                os.open(.perch)
            }
            .accessibilityLabel("Perch")
            GlassCircleButton(symbol: "magnifyingglass") {
                os.toggleControlCenter(false)
                os.goHome()
                os.toggleSearch(true)
            }
            .accessibilityLabel("Search")
            GlassCircleButton(symbol: "lock.fill") {
                os.lock()
            }
            .accessibilityLabel("Lock")
        }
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
