import SwiftUI
import UserNotifications

/// One Kestrel OS notification.
@available(iOS 26.0, *)
struct KNote: Identifiable, Codable, Equatable {
    var id = UUID()
    var app: String
    var title: String
    var body: String
    var date = Date()
    var read = false
    /// Where in the app a tap leads, like a page of Settings.
    var payload: String?

    var appID: AppID? { AppID(rawValue: app) }
}

/// Kestrel OS's notifications: banners, Notification Center, the lock
/// screen and icon badges all read this store.
@available(iOS 26.0, *)
@MainActor
final class KNotificationStore: ObservableObject {
    static let shared = KNotificationStore()

    @Published private(set) var notes: [KNote] = []
    /// The banner showing now, if any.
    @Published var banner: KNote?
    private var bannerTask: Task<Void, Never>?

    private init() {
        notes = KStore.load([KNote].self, from: "notifications.json") ?? []
        if UserDefaults.standard.object(forKey: "os.welcomeNotes4") == nil {
            UserDefaults.standard.set(true, forKey: "os.welcomeNotes4")
            notes.insert(contentsOf: [
                KNote(app: AppID.settings.rawValue, title: "Welcome to Kestrel OS 4.0",
                      body: "Your apps now live on the real home screen, with Kestrel's own apps beside them. Tap Edit on the home screen to add widgets."),
                KNote(app: AppID.settings.rawValue, title: "Swipe down from the top corners",
                      body: "The top right corner opens Control Center. The top left corner opens Notification Center."),
                KNote(app: AppID.files.rawValue, title: "Windows on iPad",
                      body: "Kestrel apps open in windows you can move, resize and tile. Hold the green button for tiling.")
            ], at: 0)
            save()
        }
    }

    func unread(for app: String) -> Int {
        notes.filter { $0.app == app && !$0.read }.count
    }

    /// Posts a notification: it lands in Notification Center and, unless a
    /// Focus is on or banners are off, shows as a banner.
    func post(_ app: AppID, title: String, body: String, payload: String? = nil) {
        let note = KNote(app: app.rawValue, title: title, body: body, payload: payload)
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            notes.insert(note, at: 0)
            notes = Array(notes.prefix(100))
        }
        save()
        let bannersOn = UserDefaults.standard.object(forKey: SettingsKey.banners) as? Bool ?? true
        let allowed = OSState.shared.focus == nil || app == .clock
        if bannersOn && allowed {
            showBanner(note)
        }
    }

    private func showBanner(_ note: KNote) {
        bannerTask?.cancel()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { banner = note }
        KDevice.tap(.medium)
        bannerTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 4_500_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) { self?.banner = nil }
        }
    }

    func dismissBanner() {
        bannerTask?.cancel()
        withAnimation(.easeOut(duration: 0.25)) { banner = nil }
    }

    func remove(_ note: KNote) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            notes.removeAll { $0.id == note.id }
        }
        save()
    }

    func clear(app: String? = nil) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            if let app { notes.removeAll { $0.app == app } } else { notes.removeAll() }
        }
        save()
    }

    func markRead(app: String) {
        guard notes.contains(where: { $0.app == app && !$0.read }) else { return }
        for i in notes.indices where notes[i].app == app { notes[i].read = true }
        save()
    }

    private func save() {
        KStore.save(notes, to: "notifications.json")
    }
}

/// Real iOS notifications, for alarms, timers and reminders that should
/// ring even when Kestrel OS isn't open.
@available(iOS 26.0, *)
enum KLocalAlerts {
    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func schedule(id: String, title: String, body: String, at date: Date, repeatsDaily: Bool = false) {
        requestPermission()
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger: UNNotificationTrigger
        if repeatsDaily {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
        } else {
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
        }
        let request = UNNotificationRequest(identifier: "kestrel." + id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancel(id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["kestrel." + id])
    }
}

/// The glass banner that drops in from the top.
@available(iOS 26.0, *)
struct KBannerView: View {
    let note: KNote

    var body: some View {
        KNoteRow(note: note, compact: true)
            .padding(14)
            .kestrelGlass(RoundedRectangle(cornerRadius: 26, style: .continuous), interactive: true)
            .frame(maxWidth: 460)
            .padding(.horizontal, 16)
            .onTapGesture {
                KNotificationStore.shared.dismissBanner()
                if let app = note.appID { OSState.shared.open(app, payload: note.payload) }
            }
            .gesture(DragGesture(minimumDistance: 10).onEnded { value in
                if value.translation.height < -20 { KNotificationStore.shared.dismissBanner() }
            })
            .environment(\.colorScheme, .dark)
    }
}

/// A notification's icon, app name, time and text.
@available(iOS 26.0, *)
struct KNoteRow: View {
    let note: KNote
    var compact = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let app = note.appID {
                AppIcon(app: app, size: 38)
            } else {
                KestrelLogo(size: 38)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(note.appID?.name.uppercased() ?? "KESTREL OS").font(.caption2.weight(.bold)).opacity(0.7)
                    Spacer()
                    Text(note.date, format: .relative(presentation: .numeric, unitsStyle: .narrow))
                        .font(.caption2).opacity(0.7)
                }
                Text(note.title).font(.subheadline.weight(.semibold))
                Text(note.body).font(.subheadline).opacity(0.85).lineLimit(compact ? 2 : 4)
            }
        }
        .foregroundStyle(.white)
    }
}

/// A swipeable notification card, for the lock screen and Notification Center.
@available(iOS 26.0, *)
struct KNoteCard: View {
    let note: KNote
    @State private var offset: CGFloat = 0

    var body: some View {
        KNoteRow(note: note)
            .padding(14)
            .kestrelGlass(RoundedRectangle(cornerRadius: 24, style: .continuous), interactive: true)
            .offset(x: offset)
            .opacity(1 - Double(min(abs(offset), 200)) / 300)
            .gesture(
                DragGesture(minimumDistance: 14)
                    .onChanged { value in
                        if abs(value.translation.width) > abs(value.translation.height) {
                            offset = min(40, value.translation.width)
                        }
                    }
                    .onEnded { value in
                        if value.translation.width < -90 || value.predictedEndTranslation.width < -220 {
                            withAnimation(.easeOut(duration: 0.2)) { offset = -600 }
                            KNotificationStore.shared.remove(note)
                        } else {
                            withAnimation(.spring()) { offset = 0 }
                        }
                    }
            )
            .onTapGesture {
                if let app = note.appID {
                    OSState.shared.unlock()
                    OSState.shared.open(app, payload: note.payload)
                }
            }
            .accessibilityAction(named: "Clear") { KNotificationStore.shared.remove(note) }
    }
}

/// Notification Center: pulled down from the top left corner. The date,
/// the time, a few widgets and every notification, grouped by app.
@available(iOS 26.0, *)
struct KNotificationCenterView: View {
    @EnvironmentObject private var os: OSState
    @ObservedObject private var store = KNotificationStore.shared
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @State private var drag: CGFloat = 0

    private var groups: [(String, [KNote])] {
        var order: [String] = []
        var byApp: [String: [KNote]] = [:]
        for note in store.notes {
            if byApp[note.app] == nil { order.append(note.app) }
            byApp[note.app, default: []].append(note)
        }
        return order.map { ($0, byApp[$0] ?? []) }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
                .onTapGesture { os.toggleNotificationCenter(false) }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(spacing: 0) {
                            Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day())
                                .font(.title3.weight(.semibold))
                            Text(TimeText.time(context.date, use24h: use24h))
                                .font(.system(size: 96, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundStyle(.white)
                        .padding(.top, 50)
                    }

                    HStack(spacing: 12) {
                        KWidgetView(kind: "weather", wide: false, size: CGSize(width: 170, height: 170))
                        KWidgetView(kind: "calendar", wide: false, size: CGSize(width: 170, height: 170))
                    }

                    if store.notes.isEmpty {
                        Text("No older notifications")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .padding(.top, 30)
                    } else {
                        HStack {
                            Text("Notification Center").font(.title3.bold())
                            Spacer()
                            Button("Clear All") { store.clear() }
                                .buttonStyle(.glass)
                        }
                        .foregroundStyle(.white)
                        GlassEffectContainer(spacing: 10) {
                            VStack(spacing: 10) {
                                ForEach(groups, id: \.0) { group in
                                    ForEach(group.1.prefix(3)) { note in
                                        KNoteCard(note: note)
                                    }
                                    if group.1.count > 3 {
                                        Text("\(group.1.count - 3) more from \(AppID(rawValue: group.0)?.name ?? "Kestrel OS")")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white.opacity(0.7))
                                    }
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: 520)
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity)
            }
        }
        .environment(\.colorScheme, .dark)
        .offset(y: min(0, drag))
        .simultaneousGesture(
            DragGesture(minimumDistance: 30)
                .onChanged { value in
                    if value.translation.height < 0 && abs(value.translation.height) > abs(value.translation.width) {
                        drag = value.translation.height
                    }
                }
                .onEnded { value in
                    if value.translation.height < -120 {
                        os.toggleNotificationCenter(false)
                    }
                    withAnimation(.spring()) { drag = 0 }
                }
        )
    }
}
