import SwiftUI

/// Kestrel Sign: certificates, profiles, .ipa files, signing and the iPad's own
/// Home Screen in one app.
@available(iOS 26.0, *)
struct KSignApp: View {
    enum Page: Hashable { case dashboard, apps, sideload, certificates, activity, options }

    @Environment(\.kPayload) private var payload
    @State private var page: Page = .dashboard

    var body: some View {
        TabView(selection: $page) {
            Tab("Dashboard", systemImage: "gauge.with.dots.needle.67percent", value: .dashboard) {
                NavigationStack { KSignDashboard(page: $page) }
            }
            Tab("Apps", systemImage: "square.stack.3d.down.right.fill", value: .apps) {
                NavigationStack { KIPAManager { page = .sideload } }
            }
            Tab("Home Screen", systemImage: "apps.ipad", value: .sideload) {
                NavigationStack { KSideloadPage() }
            }
            Tab("Certificates", systemImage: "checkmark.seal.fill", value: .certificates) {
                NavigationStack { KCertificatesPage() }
            }
            Tab("Activity", systemImage: "clock.arrow.circlepath", value: .activity) {
                NavigationStack { KSignActivityPage() }
            }
            Tab("Options", systemImage: "slider.horizontal.3", value: .options) {
                NavigationStack { KSignOptionsPage() }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .task { await KCertificateStore.shared.refresh() }
        .onAppear {
            switch payload {
            case "certificates": page = .certificates
            case "apps": page = .apps
            case "sideload": page = .sideload
            default: break
            }
        }
    }
}

/// How each certificate state looks, everywhere in Kestrel Sign.
@available(iOS 26.0, *)
extension KSignCertificate.State {
    var label: String {
        switch self {
        case .ready: "Ready to sign"
        case .expiring(let days): days == 0 ? "Expires today" : days == 1 ? "Expires in 1 day" : "Expires in \(days) days"
        case .expired: "Expired"
        case .otherTeam: "Another team, can't sign here"
        }
    }

    var symbol: String {
        switch self {
        case .ready: "checkmark.seal.fill"
        case .expiring: "clock.badge.exclamationmark.fill"
        case .expired: "xmark.seal.fill"
        case .otherTeam: "person.2.slash.fill"
        }
    }

    var color: Color {
        switch self {
        case .ready: .green
        case .expiring: .orange
        case .expired: .red
        case .otherTeam: .secondary
        }
    }
}

/// A ring that empties as a date gets closer.
@available(iOS 26.0, *)
struct KExpiryRing: View {
    let starts: Date?
    let expires: Date?
    var size = 92.0

    var body: some View {
        let days = expires.map(KSignTime.days(until:))
        let color: Color = switch days {
        case nil: .secondary
        case let left? where left <= 3: .red
        case let left? where left <= 14: .orange
        default: .green
        }
        ZStack {
            Circle().stroke(color.opacity(0.2), lineWidth: size * 0.09)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(color.gradient, style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.smooth(duration: 0.8), value: fraction)
            VStack(spacing: 0) {
                Text(days.map(String.init) ?? "–")
                    .font(.system(size: size * 0.3, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                Text(days == 1 ? "day" : "days").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(size * 0.05)
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(days.map { "\($0) days left" } ?? "Expiry date unknown")
    }

    private var fraction: Double {
        guard let expires else { return 0 }
        let left = expires.timeIntervalSinceNow
        guard left > 0 else { return 0 }
        let whole = starts.map { expires.timeIntervalSince($0) } ?? 365 * 86_400
        return min(1, max(0.02, left / max(whole, 1)))
    }
}

/// An .ipa's own icon, or a stand-in.
@available(iOS 26.0, *)
struct KIPAIcon: View {
    let ipa: KIPA
    var size = 52.0
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Rectangle().fill(.quaternary)
                Image(systemName: "app.dashed").font(.title2).foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.225))
        .task(id: ipa.id) {
            let url = ipa.iconURL
            image = await Task.detached { UIImage(contentsOfFile: url.path)?.preparingForDisplay() }.value
        }
        .accessibilityHidden(true)
    }
}
