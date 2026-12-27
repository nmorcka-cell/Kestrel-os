//
//  KTerminals.swift
//  Kestrel OS
//
//  Terminal's tabs, and the settings for how they look.
//

import SwiftUI

/// Terminal color themes. All made for Kestrel OS.
struct KTerminalTheme: Identifiable, Equatable {
    let id: String
    let name: String
    let background: UInt32
    let foreground: UInt32
    let cursor: UInt32
    let ansi: [UInt32]

    static let all: [KTerminalTheme] = [
        .init(id: "night", name: "Kestrel Night", background: 0x10141F, foreground: 0xDCE3F2, cursor: 0xFF9F5A,
              ansi: [0x1B2233, 0xF2637E, 0x58D69B, 0xF5C361, 0x5EA2FF, 0xB48CFF, 0x4FD1DE, 0xC6CFE0,
                     0x55607A, 0xFF8CA1, 0x86EBB9, 0xFFD98C, 0x8FC0FF, 0xCFB3FF, 0x86E7F0, 0xFFFFFF]),
        .init(id: "coal", name: "Coal", background: 0x000000, foreground: 0xE8E8E8, cursor: 0xFFFFFF,
              ansi: [0x1C1C1C, 0xE5484D, 0x46A758, 0xF5B83D, 0x3E8BFF, 0xAB6BE8, 0x2FB8B0, 0xD0D0D0,
                     0x6A6A6A, 0xFF7A7E, 0x75D487, 0xFFD36E, 0x79B1FF, 0xCB9BFF, 0x6EE0DA, 0xFFFFFF]),
        .init(id: "paper", name: "Paper", background: 0xFBF8F1, foreground: 0x2C2A26, cursor: 0xC2512B,
              ansi: [0x2C2A26, 0xB3261E, 0x2F7D32, 0x946200, 0x1F5FBF, 0x7C3AAE, 0x0E7C86, 0x8C877C,
                     0x5F5B52, 0xD1453B, 0x3F9A43, 0xB57A00, 0x3A7BDE, 0x9A57CC, 0x1C98A3, 0x4A463E]),
        .init(id: "phosphor", name: "Phosphor", background: 0x041208, foreground: 0x5CF08A, cursor: 0xB8FFCE,
              ansi: [0x0A2413, 0xD7F06A, 0x5CF08A, 0xA9F27C, 0x45C9A0, 0x8BE3B0, 0x6CF5C8, 0xB7F7CB,
                     0x2F7D4B, 0xE6FA96, 0x8CFFB0, 0xCBFFA5, 0x75E8C5, 0xB0F5CD, 0x9CFFE0, 0xE9FFF0]),
        .init(id: "ember", name: "Ember", background: 0x1C1210, foreground: 0xF3DFD0, cursor: 0xFFB45C,
              ansi: [0x2E1E1A, 0xFF6B57, 0xA6C764, 0xFFB45C, 0x7AA7C7, 0xD98CB3, 0x7CC4AE, 0xE3CBBB,
                     0x7A5F55, 0xFF9585, 0xC7E38C, 0xFFD095, 0xA5CAE3, 0xEFB3CF, 0xA6E0CE, 0xFFF6EF]),
        .init(id: "ocean", name: "Deep Sea", background: 0x06202B, foreground: 0xCDE7EC, cursor: 0x4FE0D0,
              ansi: [0x0D303E, 0xFF7B72, 0x5CD6A9, 0xE8C46A, 0x52A8F0, 0xB59CF5, 0x4FE0D0, 0xB4D3DA,
                     0x4C7482, 0xFFA59E, 0x8CEBC7, 0xF7DB95, 0x86C6FA, 0xD0BEFF, 0x89F2E7, 0xF2FCFE]),
        .init(id: "grape", name: "Grape Soda", background: 0x1D1230, foreground: 0xEBE2FF, cursor: 0xFF7AC6,
              ansi: [0x2D1F47, 0xFF6B9A, 0x7BE0A5, 0xFFD36E, 0x7F9BFF, 0xE07BFF, 0x72DDF2, 0xD3C5F0,
                     0x75639C, 0xFF9CBC, 0xA6F0C4, 0xFFE39F, 0xAABDFF, 0xEDABFF, 0xA5ECFA, 0xFFFFFF])
    ]

    static func named(_ id: String) -> KTerminalTheme { all.first { $0.id == id } ?? all[0] }

    static func color(_ hex: UInt32) -> Color {
        Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// Terminal's settings, kept with the other app settings.
enum KTerminalPrefs {
    static let theme = "app.terminal.theme"
    static let size = "app.terminal.size"
    static let font = "app.terminal.font"
    static let cursor = "app.terminal.cursor"
    static let blink = "app.terminal.blink"
    static let meta = "app.terminal.optionMeta"
    static let keyRow = "app.terminal.keyRow"
    static let snippets = "app.terminal.snippets"
    static let servers = "app.terminal.servers"

    static let fonts = ["SF Mono", "Menlo", "Courier New"]

    static var look: KTerminalLook {
        let d = UserDefaults.standard
        let theme = KTerminalTheme.named(d.string(forKey: theme) ?? "night")
        let size = CGFloat(d.object(forKey: size) as? Double ?? 14)
        let font: UIFont
        switch d.integer(forKey: Self.font) {
        case 1: font = UIFont(name: "Menlo-Regular", size: size) ?? .monospacedSystemFont(ofSize: size, weight: .regular)
        case 2: font = UIFont(name: "CourierNewPSMT", size: size) ?? .monospacedSystemFont(ofSize: size, weight: .regular)
        default: font = .monospacedSystemFont(ofSize: size, weight: .regular)
        }
        return KTerminalLook(font: font, ansi: theme.ansi, background: theme.background, foreground: theme.foreground,
                             cursor: theme.cursor, cursorShape: d.integer(forKey: cursor),
                             blink: d.object(forKey: blink) as? Bool ?? true,
                             optionIsMeta: d.object(forKey: meta) as? Bool ?? true,
                             keyRow: d.object(forKey: keyRow) as? Bool ?? true)
    }
}

/// One tab: a terminal and the program in it.
@available(iOS 26.0, *)
@MainActor
final class KTerminalTab: ObservableObject, Identifiable {
    enum Status: Equatable {
        case starting, running
        case ended(Int)
        case failed(String)
    }

    let id = UUID()
    let screen = KTerminalScreen()
    let command: [String]
    let folder: String
    @Published var title: String
    @Published private(set) var status: Status = .starting

    private var session: KLinuxEngine.Session?
    /// Reads and writes happen here, so a busy program can't slow the screen.
    private let queue = DispatchQueue(label: "kestrel.terminal", qos: .userInteractive)

    init(title: String, command: [String], folder: String) {
        self.title = title
        self.command = command
        self.folder = folder
        screen.apply(KTerminalPrefs.look)
        screen.onTitle = { [weak self] text in
            let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty { self?.title = String(clean.prefix(40)) }
        }
        screen.onZoom = { size in
            UserDefaults.standard.set(Double(size), forKey: KTerminalPrefs.size)
            KTerminals.shared.applyLook()
        }
        screen.onOpenLink = { link in
            guard let url = URL(string: link), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return }
            OSState.shared.open(.browser, payload: link, newWindow: true)
        }
        screen.onResize = { [weak self] columns, rows in
            guard let self, let session = self.session else { return }
            self.queue.async { session.resize(columns: columns, rows: rows) }
        }
        screen.onType = { [weak self] bytes in self?.type(bytes) }
    }

    func start() async {
        status = .starting
        do {
            try await KLinux.shared.start()
            let engine = try KLinuxEngine.shared.get()
            let screen = screen, queue = queue
            let pump = KTerminalPump(screen: screen, queue: queue)
            let columns = screen.columns, rows = screen.rows
            let command = command, folder = folder
            let session = try await Task.detached(priority: .userInitiated) {
                try engine.open(command, environment: KLinuxSetup.environment(), folder: folder, columns: columns, rows: rows,
                                ready: { pump.pump() },
                                exited: { code in
                                    pump.pump()
                                    queue.async { Task { @MainActor [weak self] in self?.ended(code) } }
                                })
            }.value
            pump.attach(session)
            self.session = session
            status = .running
            // The window may have been laid out while Linux started.
            let now = (screen.columns, screen.rows)
            if now != (columns, rows) { queue.async { session.resize(columns: now.0, rows: now.1) } }
        } catch {
            status = .failed(error.localizedDescription)
            // When Linux itself didn't start, KLinux has said so already.
            if KLinux.shared.isRunning {
                KTrouble.report(.terminal, code: "LINUX-SHELL", message: error.localizedDescription, doing: "Opening a terminal tab")
            }
        }
    }

    func type(_ bytes: ArraySlice<UInt8>) {
        guard status == .running, let session else { return }
        queue.async {
            var left = bytes
            var waits = 0
            while !left.isEmpty && waits < 200 {
                let before = left.count
                left = session.write(left)
                // The program is behind. Give it a moment, up to two seconds.
                if left.count == before { waits += 1; usleep(10_000) }
            }
        }
    }

    func type(_ text: String) { type(Array(text.utf8)[...]) }

    private func ended(_ code: Int) {
        status = .ended(code)
        KLinux.shared.refresh()
        screen.feed(code == 0 ? "\r\n\u{1B}[2m[Ended]\u{1B}[0m\r\n" : "\r\n\u{1B}[2m[Ended with code \(code)]\u{1B}[0m\r\n")
    }

    func close() {
        let old = session
        session = nil
        queue.async { old?.close() }
    }
}

/// Moves output from a program to its screen, on the tab's queue.
final class KTerminalPump: @unchecked Sendable {
    private let screen: KTerminalScreen
    private let queue: DispatchQueue
    private weak var session: KLinuxEngine.Session?

    init(screen: KTerminalScreen, queue: DispatchQueue) {
        self.screen = screen
        self.queue = queue
    }

    func attach(_ session: KLinuxEngine.Session) {
        queue.async { self.session = session; self.drain() }
    }

    func pump() { queue.async { self.drain() } }

    private func drain() {
        guard let session else { return }
        while true {
            let bytes = session.read(limit: 16384)
            if bytes.isEmpty { return }
            screen.feed(bytes)
        }
    }
}

@available(iOS 26.0, *)
@MainActor
final class KTerminals: ObservableObject {
    static let shared = KTerminals()

    @Published private(set) var tabs: [KTerminalTab] = []
    @Published var selected: UUID?

    static let loginShell = ["/bin/login", "-p", "-f", "root"]

    var current: KTerminalTab? { tabs.first { $0.id == selected } ?? tabs.last }

    /// Opens a tab. With no command it is a normal shell.
    @discardableResult
    func open(_ title: String = "Alpine Linux", command: [String]? = nil, folder: String = "/root") -> KTerminalTab {
        let tab = KTerminalTab(title: title, command: command ?? Self.loginShell, folder: folder)
        tabs.append(tab)
        selected = tab.id
        Task { await tab.start() }
        return tab
    }

    /// Runs a script in a new tab, then leaves a shell open so the result stays readable.
    @discardableResult
    func run(_ script: String, title: String, folder: String = "/root") -> KTerminalTab {
        open(title, command: ["/bin/sh", "-lc", "\(script)\nexec /bin/sh -l"], folder: folder)
    }

    func close(_ tab: KTerminalTab) {
        tab.close()
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.remove(at: index)
        if selected == tab.id { selected = tabs.isEmpty ? nil : tabs[min(index, tabs.count - 1)].id }
    }

    func applyLook() {
        let look = KTerminalPrefs.look
        for tab in tabs { tab.screen.apply(look) }
    }

    /// Text made safe to put in a shell command.
    nonisolated static func quote(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
