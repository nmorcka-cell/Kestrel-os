//
//  PerchTerminal.swift
//  Kestrel OS — Perch tweak store
//
//  A command line inside Perch. File and package commands are built in and
//  work inside Kestrel OS's own storage. Everything else runs in Kestrel OS's
//  Linux, the same one as in the Terminal app.
//

import SwiftUI

@available(iOS 26.0, *)
struct TerminalLine: Identifiable, Hashable {
    enum Kind { case input, output, error, info }
    let id = UUID()
    let text: String
    let kind: Kind
}

@available(iOS 26.0, *)
@MainActor
final class PerchShell: ObservableObject {
    static let shared = PerchShell()

    @Published private(set) var lines: [TerminalLine] = []
    @Published private(set) var busy = false
    private(set) var history: [String] = []

    /// Everything the shell can reach: Kestrel OS's own app folder.
    private let root = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true).standardizedFileURL
    private var cwd: URL
    private var store: PerchStore { PerchStore.shared }

    private init() {
        cwd = LCPath.docPath.standardizedFileURL
        lines = [TerminalLine(text: "Perch command line. Type help to see what it can do.", kind: .info)]
    }

    var prompt: String { "kestrel:\(display(cwd)) mobile$" }

    // MARK: Output

    private func out(_ text: String) { lines.append(TerminalLine(text: text, kind: .output)) }
    private func err(_ text: String) { lines.append(TerminalLine(text: text, kind: .error)) }
    private func info(_ text: String) { lines.append(TerminalLine(text: text, kind: .info)) }

    private func display(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        if path == root.path { return "~" }
        if path.hasPrefix(root.path + "/") { return "~" + path.dropFirst(root.path.count) }
        return path
    }

    /// A path the person typed, resolved against the current folder. Nil when it leaves Kestrel's storage.
    private func resolve(_ text: String) -> URL? {
        var url: URL
        if text == "~" {
            url = root
        } else if text.hasPrefix("~/") {
            url = root.appendingPathComponent(String(text.dropFirst(2)))
        } else if text.hasPrefix("/") {
            url = URL(fileURLWithPath: text)
        } else {
            url = cwd.appendingPathComponent(text)
        }
        url = url.standardizedFileURL
        guard url.path == root.path || url.path.hasPrefix(root.path + "/") else { return nil }
        return url
    }

    // MARK: Running

    func run(_ input: String) {
        let trimmed = input.trimmingCharacters(in: .whitespaces)
        lines.append(TerminalLine(text: "\(prompt) \(trimmed)", kind: .input))
        guard !trimmed.isEmpty else { return }
        if history.last != trimmed { history.append(trimmed) }
        let words = Self.split(trimmed)
        guard let command = words.first?.lowercased() else { return }
        let args = Array(words.dropFirst())
        if lines.count > 2000 { lines.removeFirst(lines.count - 1500) }

        // Pipes and the like are the shell's work, and only Linux has one.
        if command != "linux", trimmed.contains(where: { "|;&<>`".contains($0) }) || trimmed.contains("$(") {
            linux(trimmed)
            return
        }
        switch command {
        case "linux":
            if args.isEmpty { openTerminal(nil) }
            else { linux(String(trimmed.dropFirst(command.count)).trimmingCharacters(in: .whitespaces)) }
        case "terminal": openTerminal(nil)
        case "help", "?": help()
        case "clear": lines = []
        case "pwd": out(display(cwd))
        case "cd": cd(args)
        case "ls": ls(args)
        case "cat": cat(args)
        case "mkdir": mkdir(args)
        case "touch": touch(args)
        case "rm": rm(args)
        case "mv": move(args, copy: false)
        case "cp": move(args, copy: true)
        case "echo": out(args.joined(separator: " "))
        case "whoami": out("mobile")
        case "uname":
            out(args.contains("-a") ? "Kestrel OS \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (Darwin, \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)) arm64" : "Kestrel OS")
        case "date": out(Date().formatted(date: .complete, time: .standard))
        case "history":
            for (i, line) in history.enumerated() { out("\(i + 1)  \(line)") }
        case "apt", "apt-get", "perch":
            Task { await package(args) }
        case "sudo", "su":
            err("\(command): there's no root of iPadOS here. Commands that go to Linux already run as its root.")
        default:
            linux(trimmed)
        }
    }

    // MARK: Linux

    /// Programs that take over the whole screen or wait for typing.
    private static let fullScreen: Set<String> = [
        "sh", "ash", "bash", "zsh", "vi", "vim", "nano", "top", "htop", "less", "more", "man", "tmux", "screen", "mc", "ssh", "telnet", "ftp",
        "irb", "lua", "sqlite3", "passwd", "watch", "adduser"
    ]

    private func openTerminal(_ line: String?) {
        if let line { KTerminals.shared.run(line, title: Self.split(line).first ?? "Command") }
        OSState.shared.open(.terminal)
        info(line == nil ? "Opened Terminal." : "This needs a full screen, so it opened in Terminal.")
    }

    /// Runs a line in Linux and prints what it says.
    private func linux(_ line: String) {
        let words = Self.split(line)
        let first = words.first ?? ""
        if Self.fullScreen.contains(first) || (["python3", "python", "node", "qjs", "cat"].contains(first) && words.count == 1) {
            openTerminal(line)
            return
        }
        guard !busy else { err("Wait for the last command to finish."); return }
        busy = true
        // Kestrel Files is the one folder both sides can see.
        let shared = KStore.folder("Files").standardizedFileURL.path
        var folder = "/root"
        if cwd.path == shared || cwd.path.hasPrefix(shared + "/") { folder = KLinux.sharePath + cwd.path.dropFirst(shared.count) }
        if !KLinux.shared.isRunning { info("Starting Linux…") }
        Task {
            defer { busy = false }
            do {
                let result = try await KLinux.shared.run("exec timeout 300 /bin/sh -c \(KTerminals.quote(line))", folder: folder)
                var text = result.output
                while text.hasSuffix("\n") { text.removeLast() }
                if !text.isEmpty { result.code == 0 ? out(text) : err(text) }
                if result.code == 127 { info("Linux doesn't have \(first). Look for it with: linux apk search \(first)") }
                else if result.code == 143 || result.code == 124 { err("Stopped after 5 minutes. Use Terminal for long commands.") }
                else if result.code != 0, text.isEmpty { err("\(first) ended with code \(result.code).") }
            } catch {
                err(error.localizedDescription)
            }
        }
    }

    /// Splits a line into words, keeping "quoted text" together.
    static func split(_ line: String) -> [String] {
        var words: [String] = []
        var current = ""
        var quote: Character?
        var started = false
        for c in line {
            if let q = quote {
                if c == q { quote = nil } else { current.append(c) }
            } else if c == "\"" || c == "'" {
                quote = c
                started = true
            } else if c == " " || c == "\t" {
                if started || !current.isEmpty { words.append(current) }
                current = ""
                started = false
            } else {
                current.append(c)
            }
        }
        if started || !current.isEmpty { words.append(current) }
        return words
    }

    // MARK: Built-in commands

    private func help() {
        info("""
        The commands below are built in and work inside Kestrel OS's own storage (~). Any other command, and any line with a pipe, runs in Kestrel OS's Linux.

        Files
          ls [-a] [path]      list a folder
          cd [path]           change folder (cd ~ goes home)
          pwd                 show the current folder
          cat <file>          show a text file
          mkdir <folder>      make a folder
          touch <file>        make an empty file
          cp <from> <to>      copy
          mv <from> <to>      move or rename
          rm [-r] <path>      delete (-r for folders)
          echo, date, whoami, uname [-a], history, clear

        Linux
          linux <command>     run a command in Linux, like linux ls /
          linux apk add <x>   install Linux software
          terminal            open the Terminal app
          Linux sees Kestrel Files as /mnt/kestrel, and not the rest of ~.

        Packages (apt and perch work the same)
          apt update                       refresh all sources
          apt sources                      list sources
          apt add-repo <url>               add a source
          apt remove-repo <url>            remove a source
          apt search <words>               search packages
          apt show <package>               details of a package
          apt list [--installed]           list packages or what's installed
          apt apps                         list your apps and their IDs
          apt install <package> [--all | --app <id>[,<id>]]
                                           add a jailbreak app, or put a tweak into
                                           all apps or the apps you name
          apt remove <package> [--app <id>]
                                           take a tweak out of all apps or one app
        """)
    }

    private func cd(_ args: [String]) {
        guard let target = resolve(args.first ?? "~") else { return err("cd: that's outside Kestrel OS's storage") }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: target.path, isDirectory: &isDir), isDir.boolValue else {
            return err("cd: \(args.first ?? "~"): no such folder")
        }
        cwd = target
    }

    private func ls(_ args: [String]) {
        let all = args.contains("-a") || args.contains("-la") || args.contains("-al")
        let long = args.contains("-l") || args.contains("-la") || args.contains("-al")
        let pathArg = args.first { !$0.hasPrefix("-") }
        guard let target = resolve(pathArg ?? ".") else { return err("ls: that's outside Kestrel OS's storage") }
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: target.path, isDirectory: &isDir) else {
            return err("ls: \(pathArg ?? "."): no such file or folder")
        }
        guard isDir.boolValue else { return out(target.lastPathComponent) }
        guard let names = try? fm.contentsOfDirectory(atPath: target.path) else {
            return err("ls: can't read that folder")
        }
        let shown = names.filter { all || !$0.hasPrefix(".") }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        if shown.isEmpty { return }
        for name in shown {
            let url = target.appendingPathComponent(name)
            var childDir: ObjCBool = false
            fm.fileExists(atPath: url.path, isDirectory: &childDir)
            if long {
                let size = (try? fm.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
                let sizeText = childDir.boolValue ? "-" : ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
                out("\(childDir.boolValue ? "d" : "-")  \(sizeText)  \(name)\(childDir.boolValue ? "/" : "")")
            } else {
                out(name + (childDir.boolValue ? "/" : ""))
            }
        }
    }

    private func cat(_ args: [String]) {
        guard let name = args.first else { return err("cat: name a file") }
        guard let url = resolve(name) else { return err("cat: that's outside Kestrel OS's storage") }
        guard let data = try? Data(contentsOf: url) else { return err("cat: \(name): can't read it") }
        if data.count > 512 * 1024 { return err("cat: \(name) is too large to show here") }
        guard let text = String(data: data, encoding: .utf8) else { return err("cat: \(name) isn't a text file") }
        out(text)
    }

    private func mkdir(_ args: [String]) {
        guard let name = args.first(where: { !$0.hasPrefix("-") }) else { return err("mkdir: name a folder") }
        guard let url = resolve(name) else { return err("mkdir: that's outside Kestrel OS's storage") }
        do { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
        catch { err("mkdir: \(error.localizedDescription)") }
    }

    private func touch(_ args: [String]) {
        guard let name = args.first else { return err("touch: name a file") }
        guard let url = resolve(name) else { return err("touch: that's outside Kestrel OS's storage") }
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: Data())
        }
    }

    /// Folders that hold Kestrel OS itself and every app's data. Deleting them would wipe everything.
    private var protectedPaths: Set<String> {
        var set: Set<String> = [root.path, LCPath.docPath.standardizedFileURL.path]
        for sub in ["Library", "tmp", "Documents"] { set.insert(root.appendingPathComponent(sub).standardizedFileURL.path) }
        set.insert(LCPath.bundlePath.standardizedFileURL.path)
        set.insert(LCPath.dataPath.standardizedFileURL.path)
        set.insert(LCPath.tweakPath.standardizedFileURL.path)
        return set
    }

    private func rm(_ args: [String]) {
        let recursive = args.contains { $0 == "-r" || $0 == "-rf" || $0 == "-fr" || $0 == "-R" }
        let names = args.filter { !$0.hasPrefix("-") }
        guard !names.isEmpty else { return err("rm: name what to delete") }
        let fm = FileManager.default
        for name in names {
            guard let url = resolve(name) else { err("rm: \(name) is outside Kestrel OS's storage"); continue }
            if protectedPaths.contains(url.path) { err("rm: \(name) holds Kestrel OS or your apps, so it can't be deleted here"); continue }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { err("rm: \(name): no such file or folder"); continue }
            if isDir.boolValue && !recursive { err("rm: \(name) is a folder (use rm -r)"); continue }
            do { try fm.removeItem(at: url) } catch { err("rm: \(error.localizedDescription)") }
        }
    }

    private func move(_ args: [String], copy: Bool) {
        let names = args.filter { !$0.hasPrefix("-") }
        let label = copy ? "cp" : "mv"
        guard names.count == 2 else { return err("\(label): give a source and a destination") }
        guard let from = resolve(names[0]), var to = resolve(names[1]) else { return err("\(label): that's outside Kestrel OS's storage") }
        if !copy && protectedPaths.contains(from.path) { return err("mv: \(names[0]) holds Kestrel OS or your apps, so it can't be moved here") }
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: to.path, isDirectory: &isDir), isDir.boolValue {
            to = to.appendingPathComponent(from.lastPathComponent)
        }
        do {
            if copy { try FileManager.default.copyItem(at: from, to: to) }
            else { try FileManager.default.moveItem(at: from, to: to) }
        } catch {
            err("\(label): \(error.localizedDescription)")
        }
    }

    // MARK: Packages

    private func findPackage(_ name: String) -> PerchPackage? {
        let all = store.sortedPackages
        return all.first { $0.identifier.caseInsensitiveCompare(name) == .orderedSame }
            ?? all.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    private func option(_ name: String, in args: [String]) -> String? {
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    private func package(_ args: [String]) async {
        store.loadIfNeeded()
        guard let sub = args.first?.lowercased() else { return err("apt: type a command, for example apt update. Type help for the list.") }
        let rest = Array(args.dropFirst())
        busy = true
        defer { busy = false }
        switch sub {
        case "update":
            if store.repos.isEmpty { return err("apt: no sources yet. Add one with apt add-repo <url>") }
            info("Refreshing \(store.repos.count) source\(store.repos.count == 1 ? "" : "s")…")
            await store.refreshAll()
            for repo in store.repos {
                if let error = repo.lastError { err("  \(repo.displayName): \(error)") }
                else { out("  \(repo.displayName): \(repo.packageCount) packages") }
            }
        case "sources", "repos":
            if store.repos.isEmpty { return out("No sources yet.") }
            for repo in store.repos { out("\(repo.url)  (\(repo.displayName), \(repo.packageCount) packages)") }
        case "add-repo", "addrepo":
            guard let url = rest.first else { return err("apt add-repo: give the repo's address") }
            info("Adding \(url)…")
            if let message = await store.addRepo(url) { err(message) } else { out("Added.") }
        case "remove-repo", "removerepo":
            guard let typed = rest.first, let url = PerchRepo.normalize(typed),
                  store.repos.contains(where: { $0.url.lowercased() == url.lowercased() }) else {
                return err("apt remove-repo: that source isn't in your list")
            }
            store.removeRepo(store.repos.first { $0.url.lowercased() == url.lowercased() }!.url)
            out("Removed.")
        case "search":
            let query = rest.joined(separator: " ")
            guard !query.isEmpty else { return err("apt search: give some words to look for") }
            let results = store.search(query, section: nil)
            if results.isEmpty { return out("Nothing matches \"\(query)\".") }
            for p in results.prefix(60) {
                out("\(p.identifier) \(p.version)\(p.isPaid ? " [paid]" : "")\n    \(p.name): \(p.summary)")
            }
            if results.count > 60 { info("…and \(results.count - 60) more. Use more words to narrow it down.") }
        case "show":
            guard let name = rest.first, let p = findPackage(name) else { return err("apt show: no package by that name. Try apt search.") }
            out("""
            Package: \(p.identifier)
            Name: \(p.name)
            Version: \(p.version)
            Author: \(p.author ?? p.maintainer ?? "unknown")
            Section: \(p.section ?? "none")
            Source: \(store.repoName(for: p.repoURL))
            Paid: \(p.isPaid ? "yes" : "no")
            Description: \(p.summary)\(p.details.isEmpty ? "" : "\n  " + p.details)
            """)
        case "list":
            if rest.contains("--installed") {
                if store.installs.isEmpty { return out("No tweaks installed with Perch.") }
                for i in store.installs.sorted(by: { $0.packageID < $1.packageID }) {
                    out("\(i.packageID) \(i.version)  in \(i.target.label)")
                }
            } else {
                for p in store.sortedPackages.prefix(200) { out("\(p.identifier) \(p.version)") }
                if store.sortedPackages.count > 200 { info("…\(store.sortedPackages.count - 200) more. Use apt search to find one.") }
            }
        case "apps":
            let apps = store.guestApps
            if apps.isEmpty { return out("No apps yet.") }
            for app in apps {
                out("\(app.appInfo.bundleIdentifier() ?? "?")  \(app.appInfo.displayName() ?? "")\(app.appInfo.isShared ? "  (shared, can't take tweaks)" : "")")
            }
        case "install":
            await install(rest)
        case "remove", "uninstall", "purge":
            guard let name = rest.first(where: { !$0.hasPrefix("-") }) else { return err("apt remove: name a package") }
            var records = store.installs.filter { $0.packageID.caseInsensitiveCompare(name) == .orderedSame }
            if let id = option("--app", in: rest) {
                records = records.filter { if case .app(let bundleID, _, _) = $0.target { return bundleID == id } else { return false } }
            }
            if records.isEmpty { return err("apt remove: \(name) isn't installed with Perch\(option("--app", in: rest) != nil ? " in that app" : "")") }
            for record in records {
                store.uninstall(record)
                out("Removed \(record.packageID) from \(record.target.label).")
            }
            info("Close and reopen the app for the change to take effect. Apps added from packages are removed on the Apps screen.")
        default:
            err("apt: unknown command \(sub). Type help for the list.")
        }
    }

    private func install(_ args: [String]) async {
        guard let name = args.first(where: { !$0.hasPrefix("-") }) else { return err("apt install: name a package") }
        guard let package = findPackage(name) else { return err("apt install: no package called \(name). Run apt update, then apt search.") }
        info("Downloading \(package.name) \(package.version)…")
        let staged: PerchStaged
        do {
            staged = try await store.prepare(package)
        } catch {
            KTrouble.report(.terminal, code: "APT-GET", message: error.localizedDescription, doing: "Running apt install \(package.identifier) in Terminal")
            return err("apt install: \(error.localizedDescription)")
        }
        defer { store.discard(staged) }
        for note in staged.notes + staged.tweaks.flatMap(\.notes) { info("Note: \(note)") }

        for app in staged.apps {
            do {
                try await store.addApp(app)
                out("Adding the app \(app.name) to Kestrel. Its progress shows on the Apps screen.")
            } catch {
                err("apt install: \(app.name): \(error.localizedDescription)")
            }
        }
        guard !staged.tweaks.isEmpty else { return }
        guard staged.canInstall else {
            return err(staged.systemOnly
                ? "apt install: this tweak only changes SpringBoard or the system, which Kestrel can't change."
                : "apt install: none of its tweak libraries can load in Kestrel's apps.")
        }
        let allApps = args.contains("--all")
        var targets: [LCAppModel] = []
        if let list = option("--app", in: args) {
            let ids = Set(list.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
            targets = store.guestApps.filter { ids.contains($0.appInfo.bundleIdentifier() ?? "") }
            let missing = ids.subtracting(targets.compactMap { $0.appInfo.bundleIdentifier() })
            for id in missing { err("apt install: no app with the ID \(id). apt apps lists them.") }
        } else if !allApps {
            let wanted = staged.filterBundleIDs
            targets = store.guestApps.filter { wanted.contains(($0.appInfo.bundleIdentifier() ?? "").lowercased()) }
            if !targets.isEmpty {
                info("Putting it into the apps it's made for: \(targets.compactMap { $0.appInfo.displayName() }.joined(separator: ", ")).")
            }
        }
        guard allApps || !targets.isEmpty else {
            return err("apt install: say where it goes, with --all or --app <id>. apt apps lists your apps.")
        }
        do {
            let notes = try await store.install(staged, allApps: allApps, apps: targets)
            for note in notes { info("Note: \(note)") }
            out("Installed \(package.identifier) \(package.version)\(allApps ? " for all apps" : ""). Close and reopen the app to load it.")
        } catch {
            KTrouble.report(.terminal, code: "APT-INSTALL", message: error.localizedDescription, doing: "Running apt install \(package.identifier) in Terminal")
            err("apt install: \(error.localizedDescription)")
        }
    }
}

@available(iOS 26.0, *)
struct PerchTerminalView: View {
    @ObservedObject private var shell = PerchShell.shared
    @State private var input = ""
    @State private var historyIndex: Int?
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(shell.lines) { line in
                                Text(line.text)
                                    .font(.system(.footnote, design: .monospaced))
                                    .foregroundStyle(color(line.kind))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .id(line.id)
                            }
                        }
                        .padding(12)
                    }
                    .onChange(of: shell.lines.count) { _, _ in
                        if let last = shell.lines.last {
                            withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }
                .background(Color.black)
                .onTapGesture { focused = true }

                HStack(spacing: 8) {
                    Text(shell.prompt)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(.green)
                        .lineLimit(1)
                        .layoutPriority(-1)
                    TextField("command", text: $input)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(.white)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focused)
                        .submitLabel(.go)
                        .onSubmit(send)
                    if shell.busy { ProgressView().tint(.white) }
                    Button { previous() } label: { Image(systemName: "chevron.up") }
                        .accessibilityLabel("Previous command")
                    Button(action: send) { Image(systemName: "return") }
                        .accessibilityLabel("Run")
                }
                .tint(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color(white: 0.08))
            }
            .navigationTitle("Terminal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Help") { shell.run("help") }
                }
            }
            .onAppear { focused = true }
        }
    }

    private func color(_ kind: TerminalLine.Kind) -> Color {
        switch kind {
        case .input: return .green
        case .output: return .white
        case .error: return Color(red: 1, green: 0.45, blue: 0.45)
        case .info: return Color(red: 0.6, green: 0.75, blue: 1)
        }
    }

    private func send() {
        let line = input
        input = ""
        historyIndex = nil
        shell.run(line)
        focused = true
    }

    private func previous() {
        guard !shell.history.isEmpty else { return }
        let index = max(0, (historyIndex ?? shell.history.count) - 1)
        historyIndex = index
        input = shell.history[index]
    }
}
