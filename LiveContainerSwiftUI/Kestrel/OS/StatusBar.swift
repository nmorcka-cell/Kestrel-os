import SwiftUI

@available(iOS 26.0, *)
struct StatusBar: View {
    var foreground: Color = .white
    @ObservedObject private var colors = KPaletteStore.shared
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @EnvironmentObject private var os: OSState
    @ObservedObject private var battery = KBattery.shared
    @AppStorage("tinker.statusText") private var statusText = ""
    @AppStorage("tinker.showSeconds") private var showSeconds = false
    @AppStorage("tinker.hideBatteryText") private var hideBatteryText = false
    @AppStorage("tinker.hideSignal") private var hideSignal = false
    @AppStorage("tinker.showDate") private var showDate = false

    private var shown: Color { colors.palette.statusBar?.color ?? foreground }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 6) {
                Text(TimeText.time(context.date, use24h: use24h, seconds: showSeconds))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                if showDate {
                    Text(context.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                }
                if let focus = os.focus {
                    Image(systemName: focus.symbol)
                        .transition(.scale.combined(with: .opacity))
                }
                Spacer()
                if !statusText.isEmpty {
                    Text(statusText).lineLimit(1)
                }
                if os.airplaneOn {
                    Image(systemName: "airplane")
                } else if !hideSignal {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                }
                if os.wifiOn {
                    Image(systemName: "wifi")
                }
                BatteryView(level: battery.level, color: shown, charging: battery.isCharging, showsPercent: !hideBatteryText)
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(shown)
            .padding(.horizontal, 22)
            .frame(height: 30)
        }
    }
}

@available(iOS 26.0, *)
struct BatteryView: View {
    let level: Double
    let color: Color
    var charging = false
    var showsPercent = true

    var body: some View {
        HStack(spacing: 3) {
            if showsPercent {
                Text("\(Int(level * 100))%")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            HStack(spacing: 1) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .stroke(color.opacity(0.6), lineWidth: 1)
                        .frame(width: 25, height: 12)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(charging ? Color.green : (level < 0.2 ? Color.red : color))
                        .frame(width: max(2, 21 * level), height: 8)
                        .padding(.leading, 2)
                }
                RoundedRectangle(cornerRadius: 1)
                    .fill(color.opacity(0.6))
                    .frame(width: 2, height: 4)
            }
            .overlay {
                if charging {
                    Image(systemName: "bolt.fill").font(.system(size: 8, weight: .black)).foregroundStyle(.yellow)
                }
            }
        }
    }
}
