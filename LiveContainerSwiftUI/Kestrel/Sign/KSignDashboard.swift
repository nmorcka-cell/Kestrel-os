// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI

/// The state of signing at a glance: the certificate in use, when things
/// expire, what's installed, what happened lately and what needs doing.
@available(iOS 26.0, *)
struct KSignDashboard: View {
    @Binding var page: KSignApp.Page

    @ObservedObject private var store = KCertificateStore.shared
    @ObservedObject private var profiles = KProfileStore.shared
    @ObservedObject private var library = KIPALibrary.shared
    @ObservedObject private var queue = KSignQueue.shared
    @ObservedObject private var shared = DataManager.shared.model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var storage: KSignStorage?

    private struct Issue: Identifiable {
        let id: String
        let text: String
        let page: KSignApp.Page
        let color: Color
    }

    private var issues: [Issue] {
        var list: [Issue] = []
        if let active = store.active {
            switch active.state {
            case .expired: list.append(Issue(id: "expired", text: "\(active.name) has expired. Apps signed with it won't open.", page: .certificates, color: .red))
            case .expiring: list.append(Issue(id: "expiring", text: "\(active.name): \(active.state.label.lowercased()).", page: .certificates, color: .orange))
            case .otherTeam, .ready: break
            }
        } else {
            list.append(Issue(id: "none", text: "Add a certificate to sign apps.", page: .certificates, color: .orange))
        }
        if let problem = store.engineProblem { list.append(Issue(id: "engine", text: problem, page: .certificates, color: .red)) }
        if case .failed(let reason) = store.engine.result(for: .signing) {
            list.append(Issue(id: "test", text: "The signing test failed: \(reason)", page: .certificates, color: .red))
        }
        let unsigned = shared.apps.filter { !$0.appInfo.signVerified && !$0.appInfo.dontSign }.count
        if unsigned > 0 && store.active != nil {
            list.append(Issue(id: "unsigned", text: unsigned == 1 ? "1 app isn't signed yet." : "\(unsigned) apps aren't signed yet.", page: .apps, color: .orange))
        }
        for record in queue.history.prefix(8) where !record.succeeded {
            list.append(Issue(id: record.id.uuidString, text: "\(record.name): \(record.message ?? "Signing failed.")", page: .activity, color: .red))
        }
        return Array(list.prefix(5))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                hero
                Button { page = .sideload } label: {
                    Label("Home Screen · Sign & Refresh", systemImage: "arrow.triangle.2.circlepath")
                        .frame(maxWidth: .infinity).padding(.vertical, 6)
                }.buttonStyle(.glassProminent)
                if !queue.pending.isEmpty { KSignQueueCard() }
                tiles
                if !issues.isEmpty { issueCard }
                if !queue.history.isEmpty { recent }
            }
            .frame(maxWidth: 900)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Kestrel Sign")
        .kPage()
        .task(id: "\(library.items.count)-\(shared.apps.count)") { storage = await KSignStorage.measure() }
        .refreshable {
            await store.refresh()
            storage = await KSignStorage.measure()
        }
    }

    // MARK: The certificate

    private var hero: some View {
        let layout = sizeClass == .compact ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18)) : AnyLayout(HStackLayout(spacing: 20))
        return layout {
            Button { page = .certificates } label: {
                HStack(spacing: 18) {
                    if let active = store.active {
                        KExpiryRing(starts: active.starts, expires: active.expires)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Signing with").font(.subheadline).foregroundStyle(.secondary)
                            Text(active.name).font(.title3.bold()).lineLimit(2)
                            Label(active.state.label, systemImage: active.state.symbol)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(active.state.color)
                        }
                    } else {
                        Image(systemName: "person.badge.key.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.tint)
                            .frame(width: 92, height: 92)
                            .background(.tint.opacity(0.15), in: .circle)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Add Your Certificate").font(.title3.bold())
                            Text("Import the .p12 from the SideStore that installed Kestrel OS.").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .multilineTextAlignment(.leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if let profile = profiles.kestrels {
                HStack(spacing: 14) {
                    KExpiryRing(starts: profile.created, expires: profile.expires, size: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Kestrel OS itself").font(.headline)
                        Text("Refresh it in SideStore or under Home Screen before this runs out.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 24))
                .frame(maxWidth: sizeClass == .compact ? .infinity : 300)
            }
        }
        .padding(20)
        .kCard(radius: 34, padding: nil)
    }

    // MARK: Numbers

    private var tiles: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
            tile("Installed Apps", "\(shared.apps.count)", "square.grid.2x2.fill", .blue, .apps)
            tile("Imported IPAs", "\(library.items.count)", "shippingbox.fill", .purple, .apps)
            tile("On the Home Screen", "\(SigningWidgetState.shared.apps.filter { !KV2Rules.isHost($0.id, signedID: Bundle.main.bundleIdentifier) }.count)", "apps.ipad", .teal, .sideload)
            tile("Signed", "\(queue.history.filter(\.succeeded).count)", "signature", .green, .activity)
            tile("Storage", storage?.total.formatted(.byteCount(style: .file)) ?? "…", "internaldrive.fill", .orange, .options)
        }
    }

    private func tile(_ title: String, _ value: String, _ symbol: String, _ color: Color, _ target: KSignApp.Page) -> some View {
        Button { page = target } label: {
            VStack(alignment: .leading, spacing: 10) {
                KSymbolTile(symbol: symbol, color: color, size: 36)
                Text(value).font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit().contentTransition(.numericText()).minimumScaleFactor(0.6).lineLimit(1)
                Text(title).font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .kCard(radius: 28, padding: nil)
        }
        .buttonStyle(KCardPress())
        .accessibilityElement(children: .combine)
    }

    private var issueCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Needs Attention").font(.headline).padding(.bottom, 4)
            ForEach(issues) { issue in
                Button { page = issue.page } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(issue.color)
                        Text(issue.text).font(.subheadline).lineLimit(3).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(.tertiary)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard(radius: 28, padding: nil)
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recently Signed").font(.headline)
            ForEach(queue.history.prefix(4)) { KSignRecordRow(record: $0) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard(radius: 28, padding: nil)
    }
}

/// How much space signing takes.
struct KSignStorage {
    var ipas: Int64
    var apps: Int64
    var total: Int64 { ipas + apps }

    @available(iOS 26.0, *)
    static func measure() async -> KSignStorage {
        await Task.detached(priority: .utility) {
            KSignStorage(ipas: size(of: KIPALibrary.folder), apps: size(of: LCPath.bundlePath))
        }.value
    }

    private static func size(of folder: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys)) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in walker {
            guard let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true else { continue }
            total += Int64(values.totalFileAllocatedSize ?? 0)
        }
        return total
    }
}

/// The queue, with the running job's progress.
@available(iOS 26.0, *)
struct KSignQueueCard: View {
    @ObservedObject private var queue = KSignQueue.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Signing").font(.headline)
                Spacer()
                Text("\(queue.jobs.count - queue.pending.count) of \(queue.jobs.count)").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }
            ForEach(queue.jobs) { job in
                KSignJobRow(job: job)
                    .transition(.blurReplace)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kCard(radius: 28, padding: nil)
    }
}

@available(iOS 26.0, *)
struct KSignJobRow: View {
    let job: KSignJob
    @ObservedObject private var queue = KSignQueue.shared

    var body: some View {
        HStack(spacing: 14) {
            icon
            VStack(alignment: .leading, spacing: 5) {
                Text(job.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                switch job.state {
                case .running: ProgressView(value: queue.progress).animation(.smooth, value: queue.progress)
                case .waiting: Text("Waiting").font(.caption).foregroundStyle(.secondary)
                case .done: Text("Done").font(.caption).foregroundStyle(.green)
                case .stopped: Text("Stopped").font(.caption).foregroundStyle(.secondary)
                case .failed(let message): Text(message).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if canStop {
                Button("Stop", systemImage: "xmark.circle.fill") { queue.stop(job) }
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .buttonStyle(.plain)
            }
        }
    }

    /// Signing an app again can't be stopped halfway: its files are changing.
    private var canStop: Bool {
        switch (job.state, job.work) {
        case (.waiting, _), (.running, .install): true
        default: false
        }
    }

    @ViewBuilder private var icon: some View {
        switch job.work {
        case .install(let ipa): KIPAIcon(ipa: ipa, size: 40)
        case .resign(let app): HomeAppIconImage(app: app, isDark: false).frame(width: 40, height: 40).clipShape(.rect(cornerRadius: 9))
        }
    }
}

@available(iOS 26.0, *)
struct KSignRecordRow: View {
    let record: KSignRecord

    private var action: String {
        switch record.action {
        case .installed: record.succeeded ? "Installed" : "Couldn't install"
        case .updated: record.succeeded ? "Updated" : "Couldn't update"
        case .resigned: record.succeeded ? "Signed again" : "Couldn't sign"
        }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: record.succeeded ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(record.succeeded ? .green : .red)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(record.name) \(record.version)").font(.subheadline.weight(.semibold))
                Text("\(action) \(record.date.formatted(.relative(presentation: .named)))").font(.caption).foregroundStyle(.secondary)
                if let message = record.message { Text(message).font(.caption).foregroundStyle(record.succeeded ? Color.secondary : .red) }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
