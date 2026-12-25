import SwiftUI

struct LockScreen: View {
    @EnvironmentObject private var os: OSState
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @AppStorage(SettingsKey.deviceName) private var deviceName = "Kestrel"
    @State private var drag: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.title3)
                        .padding(.bottom, 8)
                    Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.title3.weight(.medium))
                    Text(TimeText.time(context.date, use24h: use24h))
                        .font(.system(size: 96, weight: .thin, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.2), radius: 6)
            }
            .padding(.top, 50)

            NotificationCard(title: "Welcome to Kestrel OS",
                             message: "Hi \(deviceName) owner! Swipe up to start exploring your apps.")
                .padding(.horizontal, 24)
                .padding(.top, 30)
                .frame(maxWidth: 520)

            Spacer()

            Button {
                os.unlock()
            } label: {
                VStack(spacing: 6) {
                    Image(systemName: "chevron.compact.up")
                        .font(.system(size: 34, weight: .medium))
                    Text("Swipe up to unlock")
                        .font(.footnote.weight(.semibold))
                }
                .foregroundStyle(.white.opacity(0.9))
            }
            .buttonStyle(.plain)
            .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .offset(y: min(0, drag))
        .opacity(1 + Double(min(0, drag)) / 500)
        .gesture(
            DragGesture()
                .onChanged { value in drag = value.translation.height }
                .onEnded { value in
                    if value.translation.height < -120 || value.predictedEndTranslation.height < -300 {
                        os.unlock()
                    } else {
                        withAnimation(.spring()) { drag = 0 }
                    }
                }
        )
    }
}

struct NotificationCard: View {
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            KestrelLogo(size: 38)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("KESTREL OS").font(.caption2.weight(.bold)).opacity(0.7)
                    Spacer()
                    Text("now").font(.caption2).opacity(0.7)
                }
                Text(title).font(.subheadline.weight(.semibold))
                Text(message).font(.subheadline).opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}
