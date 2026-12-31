// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI
import UserNotifications

/// Warnings before the certificate in use, or Kestrel OS itself, expires.
@available(iOS 26.0, *)
@MainActor
enum KSignWarnings {
    static let enabledKey = "kestrel.sign.warnings"
    private static let shownKey = "kestrel.sign.warnedDay"
    private static let scheduledKey = "kestrel.sign.scheduled"
    private static let days = [7, 3, 1]

    private struct Deadline {
        let id: String
        let name: String
        let date: Date
        let advice: String
    }

    private static var isOn: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    private static var deadlines: [Deadline] {
        var list: [Deadline] = []
        if let active = KCertificateStore.shared.active, let date = active.expires {
            list.append(Deadline(id: "certificate", name: active.name, date: date, advice: "Add a new certificate in Kestrel Sign, then sign your apps again."))
        }
        if let profile = KProfileStore.shared.kestrels, let date = profile.expires {
            list.append(Deadline(id: "kestrel", name: "Kestrel OS", date: date, advice: "Refresh Kestrel OS in SideStore or in Kestrel Sign > Home Screen, or it stops opening."))
        }
        for app in SigningWidgetState.shared.apps where !KV2Rules.isHost(app.id, signedID: Bundle.main.bundleIdentifier) {
            list.append(Deadline(id: "app." + app.id, name: app.name, date: app.expirationDate, advice: "Refresh it in Kestrel Sign > Home Screen, or it stops opening."))
        }
        return list
    }

    /// Sets the iOS notifications. It asks for permission, so it runs only
    /// after the person adds a certificate or turns warnings on.
    static func schedule() {
        // An app that has left the signer's list isn't warned about any more.
        let old = UserDefaults.standard.stringArray(forKey: scheduledKey) ?? []
        for id in Set(["certificate", "kestrel"] + old) {
            for day in days { KLocalAlerts.cancel(id: "sign.\(id).\(day)") }
        }
        UserDefaults.standard.set(deadlines.map(\.id), forKey: scheduledKey)
        guard isOn else { return }
        for deadline in deadlines {
            for day in days {
                let when = deadline.date.addingTimeInterval(-Double(day) * 86_400)
                guard when > .now else { continue }
                KLocalAlerts.schedule(id: "sign.\(deadline.id).\(day)", title: "\(deadline.name) expires in \(day == 1 ? "1 day" : "\(day) days")",
                                      body: deadline.advice, at: when)
            }
        }
    }

    /// Runs when Kestrel OS opens: a banner at most once a day when something
    /// has 3 days or less, and fresh iOS notifications if they are allowed,
    /// since SideStore gives Kestrel OS a new date each time it refreshes.
    static func check() async {
        await KCertificateStore.shared.refresh()
        SigningWidgetState.shared.reload()
        if await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized { schedule() }
        guard isOn else { return }
        let today = Date.now.formatted(.iso8601.year().month().day())
        guard UserDefaults.standard.string(forKey: shownKey) != today else { return }
        for deadline in deadlines where deadline.date.timeIntervalSinceNow < 3 * 86_400 {
            UserDefaults.standard.set(today, forKey: shownKey)
            let expired = deadline.date < .now
            KNotificationStore.shared.post(.sign, title: expired ? "\(deadline.name) has expired" : "\(deadline.name) expires \(deadline.date.formatted(.relative(presentation: .named)))",
                                           body: deadline.advice)
        }
    }
}
