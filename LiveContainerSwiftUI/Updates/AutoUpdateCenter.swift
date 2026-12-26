//  Modified for Kestrel OS on 2026-12-26 (zContainer's own settings and Zeus screens removed).
//
//  AutoUpdateCenter.swift
//  LiveContainerSwiftUI
//
//  The cold-start automatic updates (2.0.0.50): the
//  汉化词表 and the StikJIT payload used to update
//  only when someone opened their settings pages.
//  Now opening zContainer checks both channels,
//  downloads and installs what is newer, and
//  reports the round in one shared desktop notice
//  with each update's notes. The installs are the
//  manual updates' own pipelines — sha256-verified,
//  backed up where a backup exists — only the
//  asking is gone. A failed item retries on the
//  next opening and says so in the notice.
//

import Foundation
import Observation

@MainActor
@Observable
final class AutoUpdateCenter {
    static let shared = AutoUpdateCenter()

    /// One item of the shared update notice: what
    /// updated (or failed), to which version, and
    /// the notes its channel published.
    struct NoticeItem: Identifiable, Equatable {
        var id: String
        var name: String
        var version: String?
        var notes: String?
        var failed: Bool
    }

    private(set) var isRunning = false

    /// Rounds run this process (2.0.0.64 heat
    /// sampler's wake counter).
    private(set) var roundCount = 0

    @ObservationIgnored private var lastRunAt: Date?

    private init() {}

    /// Runs the round once per cold start (AppRootView
    /// schedules it a few seconds in, behind the
    /// desktop's opening frames).
    func run() async {
        guard !isRunning else {
            return
        }
        isRunning = true
        defer { isRunning = false }
        roundCount += 1
        lastRunAt = Date()
        var items: [NoticeItem] = []

        // StikJIT 载荷: only a payload that exists
        // updates; a deleted one stays deleted.
        if ZCJITUpdateCenter.shared.hasPayload {
            await ZCJITUpdateCenter.shared.check()
            if let channel = ZCJITUpdateCenter.shared.available {
                if await ZCJITUpdateCenter.shared.update() {
                    items.append(NoticeItem(id: "jit", name: "JIT module", version: channel.version, notes: channel.notes, failed: false))
                } else {
                    items.append(NoticeItem(id: "jit", name: "JIT module", version: nil, notes: nil, failed: true))
                }
            }
        }

        // The desktop's pending-update state follows
        // the round at once: what just updated no
        // longer counts as waiting.
        DesktopUpdateCenter.shared.syncFromCenters()
        if !items.isEmpty {
            DesktopUpdateCenter.shared.presentAutoNotice(items)
        }
        LCUtils.zcLog("[ZC] auto-update round done items=\(items.map { "\($0.id):\($0.failed ? "failed" : $0.version ?? "?")" }.joined(separator: ","))")
    }

    /// Foreground returns count as opening zContainer
    /// too: a stale round (half an hour) runs again.
    /// A ten-minute floor between rounds (2.0.0.64
    /// heat audit): scene activations fire on every
    /// guest open and close, and each one used to
    /// re-run the whole round.
    func runIfStale() {
        let sinceLast = lastRunAt.map { Date().timeIntervalSince($0) } ?? .infinity
        let stale = sinceLast > 1800
        guard sinceLast > 600, stale else {
            return
        }
        Task { await run() }
    }
}
