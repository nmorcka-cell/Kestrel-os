//
//  KLinux.swift
//  Kestrel OS
//
//  Kestrel OS's Alpine Linux: where it is kept, setting it up, starting it and
//  the small helper commands that let it talk to Kestrel OS.
//

import SwiftUI

@available(iOS 26.0, *)
@MainActor
final class KLinux: ObservableObject {
    static let shared = KLinux()

    enum State: Equatable {
        case missing            // never set up
        case working(String, Double?)
        case ready              // set up, not running
        case running
        case stopped            // shut down from inside; needs a new launch
        case failed(String)
    }

    @Published private(set) var state: State = .missing
    /// Bytes used, worked out when a page asks.
    @Published private(set) var size: Int64?

    nonisolated static let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Kestrel/Linux", isDirectory: true)
    }()
    nonisolated static var system: URL { folder.appendingPathComponent("alpine", isDirectory: true) }
    /// Kestrel Files, seen in Linux at /mnt/kestrel.
    nonisolated static let sharePath = "/mnt/kestrel"

    private static let setupVersion = 1
    private static let setupKey = "terminal.linux.setup"

    private init() { refresh() }

    var isRunning: Bool { state == .running }

    func refresh() {
        guard case .success(let engine) = KLinuxEngine.shared else {
            if case .failure(let error) = KLinuxEngine.shared, state != .failed(error.text) {
                state = .failed(error.text)
                KTrouble.report(.terminal, code: "LINUX-ENGINE", message: error.text,
                                fix: "Install Kestrel OS again over this one. Your files stay.", doing: "Opening the Linux engine")
            }
            return
        }
        if engine.hasHalted { state = .stopped }
        else if engine.isRunning { state = .running }
        else if FileManager.default.fileExists(atPath: Self.system.appendingPathComponent("meta.db").path) { state = .ready }
        else { state = .missing }
    }

    // MARK: Set up and start

    private var starting: Task<Void, Error>?

    /// Makes sure Linux runs, setting it up the first time.
    func start() async throws {
        if state == .running { return }
        if let starting { return try await starting.value }
        let task = Task { try await reallyStart() }
        starting = task
        defer { starting = nil }
        do { try await task.value }
        catch {
            state = .failed(error.localizedDescription)
            KTrouble.report(.terminal, code: "LINUX-START", message: error.localizedDescription,
                            fix: "Close Kestrel OS and open Terminal again. If it keeps happening, erase Linux in Terminal's settings. That removes what you installed in it, so copy your files out first.",
                            doing: "Starting Linux")
            throw error
        }
    }

    private func reallyStart() async throws {
        let engine = try KLinuxEngine.shared.get()
        refresh()
        if state == .stopped { throw KLinuxError(text: "Linux was shut down. Close Kestrel OS and open it again to start it.") }
        if state == .running { return }
        if state != .ready {
            try await unpack(KLinuxEngine.bundledSystem, engine: engine)
        }
        state = .working("Starting Linux…", nil)
        let share = KStore.folder("Files")
        let hostname = "kestrel"
        try await Task.detached(priority: .userInitiated) {
            try engine.boot(KLinux.system, share: share, hostname: hostname)
        }.value
        engine.setRequestHandler { line in
            guard let line else { return }
            let text = String(cString: line)
            Task { @MainActor in KLinuxRequests.handle(text) }
        }
        if UserDefaults.standard.integer(forKey: Self.setupKey) < Self.setupVersion {
            await Task.detached { KLinuxSetup.write(to: engine) }.value
            UserDefaults.standard.set(Self.setupVersion, forKey: Self.setupKey)
        }
        state = .running
    }

    private func unpack(_ archive: URL, engine: KLinuxEngine) async throws {
        state = .working("Setting up Alpine Linux…", 0)
        try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            try fm.createDirectory(at: KLinux.folder, withIntermediateDirectories: true)
            // Unpack beside, then move, so a stop halfway leaves nothing half made.
            let fresh = KLinux.folder.appendingPathComponent("new", isDirectory: true)
            try? fm.removeItem(at: fresh)
            try engine.importSystem(archive, into: fresh) { fraction in
                Task { @MainActor in
                    if case .working(let text, _) = KLinux.shared.state { KLinux.shared.state = .working(text, fraction) }
                }
                return true
            }
            guard fm.fileExists(atPath: fresh.appendingPathComponent("data/bin").path) else {
                try? fm.removeItem(at: fresh)
                throw KLinuxError(text: "That file isn't a Linux system.")
            }
            try? fm.removeItem(at: KLinux.system)
            try fm.moveItem(at: fresh, to: KLinux.system)
            var folder = KLinux.folder
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? folder.setResourceValues(values)
        }.value
        UserDefaults.standard.removeObject(forKey: Self.setupKey)
        refresh()
    }

    // MARK: Looking after it

    /// Whether files can be swapped now: only before Linux runs in this launch.
    var canReplace: Bool { state != .running && state != .stopped }

    func measure() {
        Task.detached(priority: .utility) {
            var total: Int64 = 0
            if let walker = FileManager.default.enumerator(at: KLinux.system, includingPropertiesForKeys: [.totalFileAllocatedSizeKey]) {
                while let url = walker.nextObject() as? URL {
                    total += Int64((try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0)
                }
            }
            let sum = total
            await MainActor.run { KLinux.shared.size = sum }
        }
    }

    /// Deletes everything in Linux. The next start sets up a clean one.
    func erase() throws {
        guard canReplace else { throw KLinuxError(text: "Close Kestrel OS and open it again first, so nothing in Linux is running.") }
        if FileManager.default.fileExists(atPath: Self.system.path) { try FileManager.default.removeItem(at: Self.system) }
        UserDefaults.standard.removeObject(forKey: Self.setupKey)
        size = nil
        refresh()
    }

    /// Packs Linux into a file in Kestrel Files.
    func backUp() async throws -> URL {
        guard canReplace else { throw KLinuxError(text: "Close Kestrel OS and open it again first, so nothing in Linux is running.") }
        let engine = try KLinuxEngine.shared.get()
        let day = Date.now.formatted(.iso8601.year().month().day())
        let file = KStore.uniqueURL(in: KStore.folder("Files"), name: "Linux backup \(day).tar.gz")
        state = .working("Backing up Linux…", 0)
        defer { refresh() }
        try await Task.detached(priority: .userInitiated) {
            try engine.exportSystem(KLinux.system, to: file) { fraction in
                Task { @MainActor in
                    if case .working(let text, _) = KLinux.shared.state { KLinux.shared.state = .working(text, fraction) }
                }
                return true
            }
        }.value
        return file
    }

    /// Replaces Linux with a backup, or with another 32-bit x86 root filesystem.
    func restore(_ archive: URL) async throws {
        guard canReplace else { throw KLinuxError(text: "Close Kestrel OS and open it again first, so nothing in Linux is running.") }
        let engine = try KLinuxEngine.shared.get()
        let access = archive.startAccessingSecurityScopedResource()
        defer {
            if access { archive.stopAccessingSecurityScopedResource() }
            refresh()
        }
        try await unpack(archive, engine: engine)
    }

    // MARK: Running one command

    /// Runs a command and gives back what it printed and its exit code.
    func run(_ script: String, folder: String = "/root") async throws -> (output: String, code: Int) {
        try await start()
        let engine = try KLinuxEngine.shared.get()
        let collector = KLinuxCollector()
        let session = try engine.open(["/bin/sh", "-lc", script], environment: KLinuxSetup.environment(plain: true), folder: folder,
                                      columns: 200, rows: 50,
                                      ready: { collector.pump() },
                                      exited: { collector.finish($0) })
        collector.attach(session)
        let code = await collector.wait()
        session.close()
        return (collector.text, code)
    }
}

/// Gathers a command's output off the main thread.
final class KLinuxCollector: @unchecked Sendable {
    private let queue = DispatchQueue(label: "kestrel.linux.collect")
    private var session: KLinuxEngine.Session?
    private var bytes: [UInt8] = []
    private var code: Int?
    private var waiter: CheckedContinuation<Int, Never>?

    var text: String {
        queue.sync { String(decoding: bytes, as: UTF8.self).replacingOccurrences(of: "\r\n", with: "\n") }
    }

    func attach(_ session: KLinuxEngine.Session) {
        queue.async { self.session = session; self.drain() }
    }

    func pump() { queue.async { self.drain() } }

    private func drain() {
        guard let session else { return }
        while true {
            let more = session.read()
            if more.isEmpty { break }
            // Enough for any answer shown on a page.
            if bytes.count < 4_000_000 { bytes += more }
        }
    }

    func finish(_ code: Int) {
        queue.async {
            self.drain()
            self.code = code
            self.waiter?.resume(returning: code)
            self.waiter = nil
        }
    }

    func wait() async -> Int {
        await withCheckedContinuation { continuation in
            queue.async {
                if let code = self.code { self.drain(); continuation.resume(returning: code) }
                else { self.waiter = continuation }
            }
        }
    }
}

/// What programs in Linux can ask Kestrel OS for through /dev/kestrel.
@available(iOS 26.0, *)
@MainActor
enum KLinuxRequests {
    static func handle(_ line: String) {
        let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return }
        let value = parts[1].trimmingCharacters(in: .whitespaces)
        switch parts[0] {
        case "open":
            if value.hasPrefix("http://") || value.hasPrefix("https://") {
                OSState.shared.open(.browser, payload: value, newWindow: true)
            } else if let url = file(value) {
                KFileKind.open(url, os: OSState.shared)
            }
        case "edit":
            if let url = file(value) { OSState.shared.open(.code, payload: "file:" + url.path) }
        case "notify":
            KNotificationStore.shared.post(.terminal, title: "Terminal", body: String(value.prefix(300)))
        default:
            break
        }
    }

    /// A Linux path inside the shared folder, as a file of Kestrel OS.
    private static func file(_ path: String) -> URL? {
        guard path.hasPrefix(KLinux.sharePath + "/") else { return nil }
        let root = KStore.folder("Files").standardizedFileURL
        let url = root.appendingPathComponent(String(path.dropFirst(KLinux.sharePath.count + 1))).standardizedFileURL
        guard url.path.hasPrefix(root.path + "/"), FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }
}

/// The files Kestrel OS puts into a new Linux.
enum KLinuxSetup {
    static func environment(plain: Bool = false) -> [String: String] {
        var env = [
            "TERM": plain ? "dumb" : "xterm-256color",
            "HOME": "/root", "USER": "root", "LOGNAME": "root", "SHELL": "/bin/sh",
            "PATH": "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
            "LANG": "C.UTF-8", "KESTREL": "1"
        ]
        if !plain { env["COLORTERM"] = "truecolor" }
        let zone = TimeZone.current
        let minutes = -zone.secondsFromGMT() / 60
        // busybox reads this form without needing the time zone package.
        let letters = (zone.abbreviation() ?? "").filter(\.isLetter)
        let name = letters.count >= 3 && letters != "GMT" ? letters : "LOC"
        env["TZ"] = String(format: "\(name)%@%d:%02d", minutes < 0 ? "-" : "", abs(minutes) / 60, abs(minutes) % 60)
        return env
    }

    static func write(to engine: KLinuxEngine) {
        for (path, text, mode) in files { engine.writeFile(path, Data(text.utf8), mode: mode) }
    }

    private static let files: [(String, String, Int32)] = [
        ("/etc/hostname", "kestrel\n", 0o644),
        ("/etc/hosts", "127.0.0.1\tlocalhost kestrel\n::1\tlocalhost\n", 0o644),
        // Kestrel OS opens the terminals, so init only looks after ended programs.
        ("/etc/inittab", """
        # Kestrel OS: Terminal opens its own shells, so there are no logins here.
        # Add your own lines below to run something each time Linux starts.
        ::sysinit:/bin/true

        """, 0o644),
        ("/etc/motd", """

        Alpine Linux in Kestrel OS
          apk add <name>    install software, like python3, nano or git
          apk search <word> look for software
          /mnt/kestrel      your Kestrel Files
          kestrel           what Terminal can do


        """, 0o644),
        ("/etc/profile.d/kestrel.sh", """
        export PS1='\\[\\e[1;36m\\]\\h\\[\\e[0m\\]:\\[\\e[1;34m\\]\\w\\[\\e[0m\\]\\$ '
        export PAGER="${PAGER:-less}"
        # Node's machine code maker crashes on the emulator, so it stays off.
        # Node can still crash as it ends. qjs (apk add quickjs) doesn't.
        export NODE_OPTIONS="${NODE_OPTIONS:---jitless}"
        alias ls='ls --color=auto'
        alias ll='ls -lah'
        alias grep='grep --color=auto'

        """, 0o644),
        ("/usr/local/bin/open", """
        #!/bin/sh
        # Opens a web address in Glide, or a file from /mnt/kestrel in its Kestrel app.
        [ $# -eq 1 ] || { echo "usage: open <web address or file in /mnt/kestrel>" >&2; exit 2; }
        case "$1" in
          http://*|https://*) printf 'open %s' "$1" > /dev/kestrel ;;
          *) f="$(realpath "$1" 2>/dev/null)"
             case "$f" in
               /mnt/kestrel/*) printf 'open %s' "$f" > /dev/kestrel ;;
               *) echo "open: only files in /mnt/kestrel can be opened in Kestrel OS" >&2; exit 1 ;;
             esac ;;
        esac

        """, 0o755),
        ("/usr/local/bin/edit", """
        #!/bin/sh
        # Opens a file from /mnt/kestrel in Kestrel's Codepad.
        [ $# -eq 1 ] || { echo "usage: edit <file in /mnt/kestrel>" >&2; exit 2; }
        [ -e "$1" ] || : > "$1" || exit 1
        f="$(realpath "$1")"
        case "$f" in
          /mnt/kestrel/*) printf 'edit %s' "$f" > /dev/kestrel ;;
          *) echo "edit: only files in /mnt/kestrel open in Codepad. Use nano or vi here." >&2; exit 1 ;;
        esac

        """, 0o755),
        ("/usr/local/bin/notify", """
        #!/bin/sh
        # Shows a Kestrel OS notification, for example: make && notify "Build done"
        printf 'notify %s' "$*" > /dev/kestrel

        """, 0o755),
        ("/usr/local/bin/pbcopy", "#!/bin/sh\n# Copies what it reads to the iPad's clipboard.\ncat > /dev/clipboard\n", 0o755),
        ("/usr/local/bin/pbpaste", "#!/bin/sh\n# Prints the iPad's clipboard.\ncat /dev/clipboard\n", 0o755),
        ("/usr/local/bin/kestrel", """
        #!/bin/sh
        cat <<'TEXT'
        This is Alpine Linux, running inside Kestrel OS on an x86 emulator (iSH).
        It is slower than a computer, because iPadOS doesn't let it make machine code.
        It is not a jailbreak: it sees its own files, Kestrel Files and the network,
        and nothing else on the iPad. "root" is only root in here.

          apk update; apk add python3 git openssh nano    install software
          open https://example.com                        open a page in Glide
          open /mnt/kestrel/photo.jpg                     open a file in its app
          edit /mnt/kestrel/script.py                     edit a file in Codepad
          notify Done                                     show a notification
          echo hi | pbcopy ; pbpaste                      the iPad's clipboard
          python3 -m http.server 8000                     then open http://localhost:8000

        Programs pause while the iPad is locked or another app is in front, and they
        end when Kestrel OS closes or opens an app from the Home Screen.
        TEXT

        """, 0o755)
    ]
}
