//  Modified for Kestrel OS on 2026-12-26 (zContainer's own settings and Zeus screens removed).
//  Modified for Kestrel OS on 2026-12-26 (English text).
//
//  DesktopUpdatePrompt.swift
//  LiveContainerSwiftUI
//

import Foundation
import Observation
import SwiftUI
import UIKit

/// The desktop's update prompt (2.0.0.10): pending module
/// updates and a newer zContainer both surface on the Home
/// Screen as one banner, the way the old desktop modules
/// announced them. Module state comes from ModuleUpdateCenter
/// (the same checks the badges use); the zContainer check
/// reads this build's own source — the combined build reads
/// the combined source, the standalone the standalone one.
/// Dismissing remembers the exact update set, so the banner
/// stays gone for those versions and returns when a newer
/// one appears.
@MainActor
@Observable
final class DesktopUpdateCenter {
    static let shared = DesktopUpdateCenter()

    private(set) var moduleUpdateCount = 0
    @ObservationIgnored private var moduleSignature = ""
    @ObservationIgnored private var isRefreshing = false

    /// The update set the user dismissed, as observable
    /// state: dismiss() must change something SwiftUI can
    /// see, or the banner never leaves the screen
    /// (2.0.0.25). Persisted so a restart keeps it gone
    /// for the same versions.
    private(set) var dismissedSignature: String

    /// The update set the banner auto-hid itself for
    /// (2.0.0.47): like a system banner, it leaves on
    /// its own after a few seconds without being
    /// dismissed — the set stays pending (the badge
    /// still counts it), a newer set brings the banner
    /// back, and so does the next launch. Not
    /// persisted, unlike a manual dismissal.
    private(set) var autoHiddenSignature = ""

    private let defaults = UserDefaults.standard
    private static let dismissedKey = "ZCDesktopUpdateDismissed"
    private static let lastCheckKey = "ZCDesktopUpdateLastCheck"

    private init() {
        dismissedSignature = defaults.string(forKey: Self.dismissedKey) ?? ""
    }

    /// The exact update set on offer right now; dismissal is
    /// remembered against it.
    private var signature: String {
        "modules=\(moduleSignature)"
    }

    var hasUpdates: Bool {
        moduleUpdateCount > 0
    }

    /// Every update waiting, counted the way the Settings
    /// icon's badge counts them: each module, the zContainer
    /// update and the 汉化词表 update (2.0.0.16).
    var pendingUpdateCount: Int {
        moduleUpdateCount
    }

    /// This build's version, as the update sheet shows it.
    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    var shouldShowBanner: Bool {
        hasUpdates && signature != dismissedSignature && signature != autoHiddenSignature
    }

    /// The banner's auto-hide timer keys off this: a
    /// changed update set restarts the countdown.
    var bannerAutoHideToken: String {
        signature
    }

    /// The automatic-update round's report (2.0.0.50):
    /// one shared notice for the 汉化词表 and the
    /// StikJIT payload, each
    /// with its notes. Shown once per round, gone
    /// on its own after five seconds like a system
    /// banner; 查看更多 opens the full notes.
    private(set) var autoNoticeItems: [AutoUpdateCenter.NoticeItem] = []
    private(set) var autoNoticeDismissed = false
    private(set) var autoNoticeAutoHidden = false

    var shouldShowAutoNotice: Bool {
        !autoNoticeItems.isEmpty && !autoNoticeDismissed && !autoNoticeAutoHidden
    }

    /// Restarts the notice's five-second countdown
    /// whenever the round's report changes.
    var autoNoticeToken: String {
        autoNoticeItems.map { "\($0.id)=\($0.version ?? "-")\($0.failed ? "!" : "")" }.joined(separator: ",")
    }

    func presentAutoNotice(_ items: [AutoUpdateCenter.NoticeItem]) {
        autoNoticeItems = items
        autoNoticeDismissed = false
        autoNoticeAutoHidden = false
    }

    func dismissAutoNotice() {
        autoNoticeDismissed = true
    }

    func autoHideAutoNotice() {
        autoNoticeAutoHidden = true
    }

    /// Re-reads the auto-updated channels'
    /// pending state without the network (2.0.0.50):
    /// after an automatic round, what just updated
    /// must stop counting as waiting at once.
    func syncFromCenters() {
        syncModules()
    }

    /// Hides the banner for this update set; a newer version
    /// of anything changes the signature and brings it back.
    func dismiss() {
        dismissedSignature = signature
        defaults.set(signature, forKey: Self.dismissedKey)
    }

    /// The banner's own timeout (2.0.0.47): it steps
    /// aside for this update set without dismissing
    /// it — tapping and the close button keep their
    /// meanings, and a newer set (or the next launch)
    /// shows the banner again.
    func autoHideBanner() {
        autoHiddenSignature = signature
    }

    /// Shows the last known module updates at once, without
    /// the network.
    func refreshKnown() {
        ModuleUpdateCenter.shared.refreshKnown()
        syncModules()
    }

    /// Checks modules and the zContainer source, throttled to
    /// half an hour between network rounds.
    func refresh(force: Bool = false) async {
        guard !isRefreshing else {
            return
        }
        if !force,
           let last = defaults.object(forKey: Self.lastCheckKey) as? Date,
           Date().timeIntervalSince(last) < 1800 {
            syncModules()
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        await ModuleUpdateCenter.shared.checkAll()
        syncModules()
        defaults.set(Date(), forKey: Self.lastCheckKey)
    }

    private func syncModules() {
        let updates = ModuleUpdateCenter.shared.updates
        moduleUpdateCount = updates.count
        moduleSignature = updates.keys.sorted()
            .map { "\($0)=\(updates[$0] ?? "")" }
            .joined(separator: ",")
    }

}

/// The banner itself, dressed as an iOS notification
/// (2.0.0.25): app icon, title and body on liquid glass,
/// the proportions of a system heads-up banner. Tapping
/// opens the update flow — a zContainer update its sheet,
/// otherwise module management. The close button and a
/// swipe up both dismiss this update set.
struct DesktopUpdateBanner: View {
    @State private var showModules = false
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        let center = DesktopUpdateCenter.shared
        if center.shouldShowAutoNotice {
            AutoUpdateNoticeBanner()
        } else if center.shouldShowBanner {
            HStack(alignment: .top, spacing: 10) {
                appIcon
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Update Available")
                            .font(.system(.subheadline).weight(.semibold))
                            .foregroundStyle(.primary)
                        Spacer(minLength: 0)
                        Text("Now")
                            .font(.system(.footnote))
                            .foregroundStyle(.secondary)
                        Button {
                            center.dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(.caption2).weight(.bold))
                                .foregroundStyle(.secondary)
                                .frame(width: 24, height: 24)
                                .homeGlass(.circle, isInteractive: true)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Ignore This Update")
                    }
                    Text(bodyText(center))
                        .font(.system(.subheadline))
                        .foregroundStyle(.primary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .homeGlass(.rounded(24))
            .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
            .padding(.horizontal, 10)
            .contentShape(.rect)
            .onTapGesture {
                showModules = true
            }
            .offset(y: dragOffset)
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        dragOffset = min(0, value.translation.height)
                    }
                    .onEnded { value in
                        if value.translation.height < -36 {
                            center.dismiss()
                        }
                        dragOffset = 0
                    }
            )
            .transition(.move(edge: .top).combined(with: .opacity))
            // A system banner's own lifetime (2.0.0.47):
            // about five seconds on screen, then it
            // steps aside on its own. The countdown
            // restarts when the update set changes,
            // while a sheet it opened is up, and while
            // a finger holds it — the key carries all
            // three, so any of them changing starts
            // the five seconds over.
            .task(id: autoHideKey(center)) {
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else {
                    return
                }
                center.autoHideBanner()
            }
            .sheet(isPresented: $showModules) {
                NavigationStack {
                    LCTweakFolderView(baseUrl: LCPath.tweakPath, isRoot: true)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { showModules = false }
                            }
                        }
                }
            }
        }
    }

    /// The app's own icon at notification size, as a system
    /// banner shows it; a symbol tile stands in when the
    /// bundle icon cannot be read.
    private var appIcon: some View {
        Group {
            if let icon = UIImage(named: "AppIcon60x60") {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(.tint)
                    .overlay {
                        Image(systemName: "arrow.down.app.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white)
                    }
            }
        }
        .frame(width: 38, height: 38)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    /// What restarts the auto-hide countdown: the
    /// update set, a sheet standing open, or a finger
    /// holding the banner mid-drag.
    private func autoHideKey(_ center: DesktopUpdateCenter) -> String {
        let sheetUp = showModules
        return "\(center.bannerAutoHideToken)|\(sheetUp)|\(dragOffset != 0)"
    }

    /// Every waiting update in one body line, the way a
    /// notification's body reads.
    private func bodyText(_ center: DesktopUpdateCenter) -> String {
        var parts: [String] = []
        if center.moduleUpdateCount > 0 {
            parts.append("\(center.moduleUpdateCount) module updates")
        }
        return parts.joined(separator: " · ")
    }
}

/// The automatic-update round's notice (2.0.0.50):
/// the same notification dress as the update
/// banner, reporting what just updated — each item
/// with the first lines of its notes — and a
/// 查看更多 that opens the full notes. Five
/// seconds on screen, then it steps aside like a
/// system banner; the countdown pauses while the
/// notes sheet is up or a finger holds it.
struct AutoUpdateNoticeBanner: View {
    @State private var showNotes = false
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        let center = DesktopUpdateCenter.shared
        let items = center.autoNoticeItems
        HStack(alignment: .top, spacing: 10) {
            appIcon
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(items.contains { $0.failed } ? "Auto Update" : "Updated automatically")
                        .font(.system(.subheadline).weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer(minLength: 0)
                    Text("Now")
                        .font(.system(.footnote))
                        .foregroundStyle(.secondary)
                    Button {
                        center.dismissAutoNotice()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(.caption2).weight(.bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .homeGlass(.circle, isInteractive: true)
                            .contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Turn Off Update Notices")
                }
                ForEach(items) { item in
                    itemView(item)
                }
                if items.contains(where: { $0.notes?.isEmpty == false }) {
                    Button {
                        showNotes = true
                    } label: {
                        Label("zc.update.showMore".loc, systemImage: "chevron.down")
                            .font(.system(.subheadline).weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .homeGlass(.rounded(24))
        .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
        .padding(.horizontal, 10)
        .contentShape(.rect)
        .onTapGesture {
            if items.contains(where: { $0.notes?.isEmpty == false }) {
                showNotes = true
            }
        }
        .offset(y: dragOffset)
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { value in
                    dragOffset = min(0, value.translation.height)
                }
                .onEnded { value in
                    if value.translation.height < -36 {
                        center.dismissAutoNotice()
                    }
                    dragOffset = 0
                }
        )
        .transition(.move(edge: .top).combined(with: .opacity))
        .task(id: "\(center.autoNoticeToken)|\(showNotes)|\(dragOffset != 0)") {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, !showNotes else {
                return
            }
            center.autoHideAutoNotice()
        }
        .sheet(isPresented: $showNotes) {
            AutoUpdateNotesSheet(items: items)
        }
    }

    private func itemView(_ item: AutoUpdateCenter.NoticeItem) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(item.failed
                 ? "\(item.name) couldn't update. It will try again next time"
                 : "\(item.name) \(item.version ?? "")")
                .font(.system(.subheadline).weight(.semibold))
                .foregroundStyle(item.failed ? Color.orange : Color.primary)
            if !item.failed, let preview = Self.notesPreview(item.notes) {
                Text(preview)
                    .font(.system(.subheadline))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The first lines of an item's notes for the
    /// banner: the release-notes header lines
    /// （更新时间/文件大小） are skipped, then two to
    /// three content lines stand in for the whole.
    static func notesPreview(_ notes: String?) -> String? {
        guard let notes else {
            return nil
        }
        let lines = notes
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("Updated") && !$0.hasPrefix("Size") }
        guard !lines.isEmpty else {
            return nil
        }
        return lines.prefix(3).joined(separator: "\n")
    }

    private var appIcon: some View {
        Group {
            if let icon = UIImage(named: "AppIcon60x60") {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(.tint)
                    .overlay {
                        Image(systemName: "arrow.down.app.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white)
                    }
            }
        }
        .frame(width: 38, height: 38)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

/// The full notes behind 查看更多 (2.0.0.50):
/// every item of the round with its channel's
/// complete update notes, scrollable.
struct AutoUpdateNotesSheet: View {
    let items: [AutoUpdateCenter.NoticeItem]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(items) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.failed
                                 ? "\(item.name) couldn't update"
                                 : "\(item.name) \(item.version ?? "")")
                                .font(.system(.headline))
                            if item.failed {
                                Text("The update didn't finish this time. It will try again the next time you open Kestrel OS.")
                                    .font(.system(.subheadline))
                                    .foregroundStyle(.secondary)
                            } else if let notes = item.notes, !notes.isEmpty {
                                Text(notes)
                                    .font(.system(.subheadline))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                Text("Updated to the latest version.")
                                    .font(.system(.subheadline))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("What's New")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
