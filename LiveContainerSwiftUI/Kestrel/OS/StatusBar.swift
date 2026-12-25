import SwiftUI

@available(iOS 26.0, *)
enum FakeBattery {
    /// Drains slowly from 100% over about three hours of use.
    static func level(at date: Date) -> Double {
        let elapsed = date.timeIntervalSince(SystemClock.launchDate)
        return max(0.05, 1 - elapsed / (3 * 3600))
    }
}

@available(iOS 26.0, *)
struct StatusBar: View {
    var foreground: Color = .white
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @EnvironmentObject private var os: OSState

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 6) {
                Text(TimeText.time(context.date, use24h: use24h))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                if os.focusOn {
                    Image(systemName: "moon.fill")
                        .transition(.scale.combined(with: .opacity))
                }
                Spacer()
                if os.airplaneOn {
                    Image(systemName: "airplane")
                } else {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                }
                if os.wifiOn {
                    Image(systemName: "wifi")
                }
                BatteryView(level: FakeBattery.level(at: context.date), color: foreground)
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 22)
            .frame(height: 30)
        }
    }
}

@available(iOS 26.0, *)
struct BatteryView: View {
    let level: Double
    let color: Color

    var body: some View {
        HStack(spacing: 3) {
            Text("\(Int(level * 100))%")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
            HStack(spacing: 1) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .stroke(color.opacity(0.6), lineWidth: 1)
                        .frame(width: 25, height: 12)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(level < 0.2 ? Color.red : color)
                        .frame(width: max(2, 21 * level), height: 8)
                        .padding(.leading, 2)
                }
                RoundedRectangle(cornerRadius: 1)
                    .fill(color.opacity(0.6))
                    .frame(width: 2, height: 4)
            }
        }
    }
}
