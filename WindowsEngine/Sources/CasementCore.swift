// SPDX-License-Identifier: GPL-3.0-or-later
// Casement: the Windows program runner of Kestrel OS. Its engine is Madeira
// (https://github.com/willfaust/Madeira); these screens are Kestrel's own.

import Foundation
import SwiftUI

/// Files and folders on drive C:, and the small batch files that start things.
enum Casement {
    static let name = "Casement"
    static let version = "1.0"

    static var prefix: URL { LibraryModel.documents.appendingPathComponent("wine", isDirectory: true) }
    static var drive: URL { prefix.appendingPathComponent("drive_c", isDirectory: true) }
    /// Where programs you add are kept, one folder each: C:\Installers\<name>.
    static var installers: URL { drive.appendingPathComponent("Installers", isDirectory: true) }
    /// Casement's own batch files: C:\casement.
    static var own: URL { drive.appendingPathComponent("casement", isDirectory: true) }

    /// Windows names the profile after the iPad's user, which is "mobile".
    static var user: String {
        if let pw = getpwuid(getuid()), let name = pw.pointee.pw_name, name.pointee != 0 { return String(cString: name) }
        return "mobile"
    }

    /// Makes drive C: and the folders installers expect. Safe to call again.
    static func prepareDrive() {
        madeira_seed_prefix_if_needed(prefix.path)
        let fm = FileManager.default
        let home = "users/\(user)"
        let wanted = [
            "Program Files", "Program Files/Common Files", "Program Files (x86)", "Program Files (x86)/Common Files",
            "ProgramData", "ProgramData/Microsoft/Windows/Start Menu/Programs", "windows/temp", "Installers", "Games", "casement",
            "users/Public", "users/Public/Desktop", "users/Public/Documents",
            "\(home)/Desktop", "\(home)/Documents", "\(home)/Downloads", "\(home)/Music", "\(home)/Pictures", "\(home)/Videos",
            "\(home)/Saved Games", "\(home)/AppData/Local/Temp", "\(home)/AppData/LocalLow",
            "\(home)/AppData/Roaming/Microsoft/Windows/Start Menu/Programs",
        ]
        for path in wanted {
            let url = drive.appendingPathComponent(path, isDirectory: true)
            // A link that leads nowhere is replaced; anything else stays as it is.
            if (try? fm.destinationOfSymbolicLink(atPath: url.path)) != nil, !fm.fileExists(atPath: url.path) {
                try? fm.removeItem(at: url)
            }
            if !fm.fileExists(atPath: url.path) { try? fm.createDirectory(at: url, withIntermediateDirectories: true) }
        }
        writeHelp()
        addFirstProgram()
    }

    /// A small program to try first, put in C:\\Installers once.
    private static func addFirstProgram() {
        let key = "casement-first-program"
        guard !UserDefaults.standard.bool(forKey: key),
              let source = Bundle.main.resourceURL?.appendingPathComponent("first-program", isDirectory: true),
              FileManager.default.fileExists(atPath: source.path) else { return }
        let target = installers.appendingPathComponent("First program", isDirectory: true)
        if !FileManager.default.fileExists(atPath: target.path) {
            guard (try? FileManager.default.copyItem(at: source, to: target)) != nil else { return }
        }
        UserDefaults.standard.set(true, forKey: key)
    }

    /// C:\Some\Path for a file on the drive, or nil when it is not on it.
    static func windowsPath(_ url: URL) -> String? {
        let root = drive.resolvingSymlinksInPath().standardizedFileURL.path
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path
        if path == root { return "C:\\" }
        guard path.hasPrefix(root + "/") else { return nil }
        return "C:\\" + path.dropFirst(root.count + 1).replacingOccurrences(of: "/", with: "\\")
    }

    // MARK: Batch files

    /// Text inside a batch file: one line, and '%' doubled so cmd keeps it.
    static func batch(_ text: String) -> String {
        text.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "%", with: "%%")
    }

    private static func write(_ lines: [String], to name: String) throws {
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        let text = (["@echo off"] + lines).joined(separator: "\r\n") + "\r\n"
        try Data(text.utf8).write(to: own.appendingPathComponent(name), options: .atomic)
    }

    /// `apps`, `folders` and `helpme` work from any folder in the terminal.
    static func writeHelp() {
        try? write([
            "echo.",
            "echo   Start a program   type its name, like setup.exe",
            "echo   Install an .msi   msiexec /i name.msi",
            "echo   See files         dir",
            "echo   Go to a folder    cd \"C:\\Program Files\"",
            "echo   Make a folder     mkdir \"C:\\Games\\New folder\"",
            "echo   Your programs     apps",
            "echo   What you added    cd C:\\Installers",
            "echo   Close             exit",
            "echo.",
        ], to: "helpme.bat")
        try? write([
            "echo Programs with a Start menu or Desktop shortcut:",
            "dir /s /b \"C:\\ProgramData\\Microsoft\\Windows\\Start Menu\\*.lnk\" 2>nul",
            "dir /s /b \"%APPDATA%\\Microsoft\\Windows\\Start Menu\\*.lnk\" 2>nul",
            "dir /b \"%USERPROFILE%\\Desktop\\*.lnk\" 2>nul",
            "dir /b \"C:\\users\\Public\\Desktop\\*.lnk\" 2>nul",
            "echo.",
            "echo Start one with: start \"\" \"the whole line above\"",
        ], to: "apps.bat")
    }

    private static let terminalHead = [
        "start \"\" \"C:\\windows\\system32\\services.exe\"",
        "set PATH=C:\\casement;%PATH%",
        "set TEMP=C:\\users\\%USERNAME%\\AppData\\Local\\Temp",
        "set TMP=%TEMP%",
    ]

    /// The terminal: Wine's own cmd, in its own window.
    static func writeTerminal() throws {
        try write(terminalHead + [
            "title Casement terminal",
            "cls",
            "echo Casement terminal. Real Windows programs run here through Wine.",
            "echo Type helpme for a short list of commands.",
            "echo.",
            "cd /d C:\\Installers",
            "cmd /k prompt $P$G",
        ], to: "terminal.bat")
    }

    /// Starts `file` from inside its own folder, waits for it, then leaves a terminal open.
    static func writeRun(_ file: URL, arguments: String) throws {
        guard let path = windowsPath(file), let folder = windowsPath(file.deletingLastPathComponent()) else {
            throw CasementError.message("This program is not on drive C:. Add it again.")
        }
        let name = file.lastPathComponent
        let extra = arguments.trimmingCharacters(in: .whitespacesAndNewlines)
        let tail = extra.isEmpty ? "" : " " + batch(extra)
        let start: String
        switch file.pathExtension.lowercased() {
        case "msi": start = "msiexec /i \"\(batch(name))\"" + tail
        case "bat", "cmd": start = "call \"\(batch(name))\"" + tail
        case "lnk": start = "start /wait \"\" \"\(batch(path))\"" + tail
        default: start = "start /wait \"\" \"\(batch(name))\"" + tail
        }
        try write(terminalHead + [
            "title \(batch(file.deletingPathExtension().lastPathComponent).filter { !"&|<>^\"".contains($0) })",
            "cd /d \"\(batch(folder))\"",
            "echo Starting \"\(batch(name))\"...",
            start,
            "echo.",
            "echo It has closed (code %ERRORLEVEL%). Type exit to close this window.",
            "cmd /k prompt $P$G",
        ], to: "run.bat")
    }

    // MARK: Entries the engine starts

    static let terminalID = UUID(uuidString: "6B1E3C52-7B7C-4E27-9D3F-0C5B8A1D4E01")!
    static let runID = UUID(uuidString: "6B1E3C52-7B7C-4E27-9D3F-0C5B8A1D4E02")!

    static func entry(id: UUID, title: String, batch: String) -> LibraryEntry {
        var entry = LibraryEntry(title: title, relativePath: "casement/" + batch, bits: 0)
        entry.id = id
        entry.launchMode = "desktop"        // a Windows desktop, so every window shows
        entry.workingDirectory = "C:\\casement"
        entry.fpsMode = 1
        return entry
    }

    /// Lines the engine reads for every session of ours.
    static func applySettings() {
        setenv("MADEIRA_CONSOLE_WINDOW", "1", 1)   // the terminal keeps its window
        setenv("MADEIRA_GET_HELP", "0", 1)
        setenv("MADEIRA_GET_HELP_OFFER", "0", 1)
        setenv("MADEIRA_RATE_PROMPT", "0", 1)
        setenv("MADEIRA_PLAYER_ID", "0", 1)
        setenv("MADEIRA_LOG_OUTBOX", "0", 1)
        setenv("MADEIRA_DISCORD_LINK", "0", 1)
        setenv("MADEIRA_LINUX_AUTO_WINDOWS", "0", 1)
    }
}

enum CasementError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let text) = self { return text }; return nil }
}

// MARK: - Adding installers

struct CasementPackage: Identifiable, Equatable {
    var folder: URL
    var id: String { folder.lastPathComponent }
    var name: String { folder.lastPathComponent }
    /// Every program in the folder, the likely installer first.
    var programs: [URL]
}

enum CasementImporter {
    static let kinds: Set<String> = ["exe", "msi", "bat", "cmd"]

    /// A folder name cmd can read in any language setting.
    static func plainName(_ raw: String) -> String {
        let latin = raw.applyingTransform(.toLatin, reverse: false)?.applyingTransform(.stripDiacritics, reverse: false) ?? raw
        let kept = latin.map { c -> Character in
            c.isASCII && (c.isLetter || c.isNumber || " ._-()+".contains(c)) ? c : "_"
        }
        let name = String(kept).trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        return name.isEmpty ? "Program" : String(name.prefix(60))
    }

    static func freeFolder(_ name: String) -> URL {
        let base = plainName(name)
        var url = Casement.installers.appendingPathComponent(base, isDirectory: true), n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = Casement.installers.appendingPathComponent("\(base) \(n)", isDirectory: true); n += 1
        }
        return url
    }

    /// Copies what was picked to drive C:. A folder or an archive keeps all its files
    /// together; files picked together land in one folder, as they were.
    static func add(_ urls: [URL], progress: @escaping (Double) -> Void) throws -> URL {
        guard let first = urls.first else { throw CasementError.message("Nothing was picked.") }
        let fm = FileManager.default
        try fm.createDirectory(at: Casement.installers, withIntermediateDirectories: true)
        var isFolder: ObjCBool = false
        let scoped = urls.map { ($0, $0.startAccessingSecurityScopedResource()) }
        defer { for (url, open) in scoped where open { url.stopAccessingSecurityScopedResource() } }
        guard fm.fileExists(atPath: first.path, isDirectory: &isFolder) else {
            throw CasementError.message("The file could not be read. If it is in iCloud, download it first.")
        }

        if urls.count == 1, isFolder.boolValue {
            let target = freeFolder(first.lastPathComponent)
            try copy(first, to: target)
            return target
        }
        if urls.count == 1, ["zip", "7z"].contains(first.pathExtension.lowercased()) {
            let target = freeFolder(first.deletingPathExtension().lastPathComponent)
            let done = try ItchArchive.unpackAny(first, to: target) { written, total in
                progress(total > 0 ? Double(written) / Double(total) : 0)
            }
            guard done != nil else { throw CasementError.message("This archive could not be opened. Casement opens .zip and .7z files.") }
            return target
        }
        if ["rar", "cab", "iso"].contains(first.pathExtension.lowercased()), urls.count == 1 {
            throw CasementError.message("Casement opens .zip and .7z files. Unpack this one first, then add its folder.")
        }
        let target = freeFolder(first.deletingPathExtension().lastPathComponent)
        try fm.createDirectory(at: target, withIntermediateDirectories: true)
        do {
            for (index, url) in urls.enumerated() {
                try copy(url, to: target.appendingPathComponent(url.lastPathComponent))
                progress(Double(index + 1) / Double(urls.count))
            }
        } catch {
            try? fm.removeItem(at: target)
            throw error
        }
        return target
    }

    private static func copy(_ from: URL, to: URL) throws {
        var problem: NSError?, failure: Error?
        NSFileCoordinator().coordinate(readingItemAt: from, options: [], error: &problem) { url in
            do { try FileManager.default.copyItem(at: url, to: to) } catch { failure = error }
        }
        if let error = failure ?? problem { throw error }
    }

    /// The programs in a package, at most three folders down, the installer first.
    static func programs(in folder: URL) -> [URL] {
        guard let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return [] }
        var found: [URL] = []
        for case let url as URL in walk {
            if walk.level > 4 { walk.skipDescendants(); continue }
            if kinds.contains(url.pathExtension.lowercased()) { found.append(url) }
            if found.count >= 200 { break }
        }
        func rank(_ url: URL) -> Int {
            let name = url.deletingPathExtension().lastPathComponent.lowercased()
            let depth = url.pathComponents.count - folder.pathComponents.count
            let kind = url.pathExtension.lowercased()
            var score = depth * 10
            if name == "setup" || name == "install" || name == "installer" { score -= 8 }
            else if name.contains("setup") || name.contains("install") { score -= 6 }
            if name.contains("unins") || name.contains("redist") || name.contains("crash") { score += 15 }
            if kind == "msi" { score += 1 } else if kind != "exe" { score += 4 }
            return score
        }
        return found.sorted { (rank($0), $0.path) < (rank($1), $1.path) }
    }

    static func packages() -> [CasementPackage] {
        let list = (try? FileManager.default.contentsOfDirectory(at: Casement.installers, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
        func date(_ url: URL) -> Date { (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }
        return list.filter(\.hasDirectoryPath).sorted { date($0) > date($1) }.map { CasementPackage(folder: $0, programs: programs(in: $0)) }
    }
}

// MARK: - Installed programs

struct CasementProgram: Identifiable, Equatable {
    var title: String
    var file: URL
    var detail: String
    var id: String { file.path }
}

enum CasementPrograms {
    /// Shortcuts installers made come first. Program files with no shortcut follow.
    static func list() -> [CasementProgram] {
        let fm = FileManager.default, drive = Casement.drive, home = "users/\(Casement.user)"
        var found: [CasementProgram] = [], titles = Set<String>()
        func add(_ title: String, _ url: URL, _ detail: String) {
            guard titles.insert(title.lowercased()).inserted else { return }
            found.append(CasementProgram(title: title, file: url, detail: detail))
        }
        let shortcutPlaces = ["ProgramData/Microsoft/Windows/Start Menu", "\(home)/AppData/Roaming/Microsoft/Windows/Start Menu",
                              "\(home)/Desktop", "users/Public/Desktop"]
        for place in shortcutPlaces {
            guard let walk = fm.enumerator(at: drive.appendingPathComponent(place), includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            for case let url as URL in walk where url.pathExtension.lowercased() == "lnk" {
                let title = url.deletingPathExtension().lastPathComponent
                let low = title.lowercased()
                add(title, url, low.contains("uninstall") ? "Removes a program" : "Shortcut")
            }
        }
        let withShortcut = Set(found.map { $0.title.lowercased() })
        // Folders Wine itself makes.
        let builtIn: Set<String> = ["common files", "internet explorer", "windows media player", "windows nt", "windows defender"]
        for place in ["Program Files", "Program Files (x86)", "\(home)/AppData/Local/Programs", "Games"] {
            let root = drive.appendingPathComponent(place)
            for folder in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
            where !builtIn.contains(folder.lastPathComponent.lowercased()) {
                let exes = CasementImporter.programs(in: folder).filter { url in
                    let name = url.deletingPathExtension().lastPathComponent.lowercased()
                    return url.pathExtension.lowercased() == "exe" && !["unins", "crash", "update", "helper", "setup", "redist"].contains { name.contains($0) }
                }
                for exe in exes.prefix(3) where !withShortcut.contains(folder.lastPathComponent.lowercased()) {
                    add(exe.deletingPathExtension().lastPathComponent, exe, folder.lastPathComponent)
                }
            }
        }
        return found.sorted { ($0.detail == "Removes a program" ? 1 : 0, $0.title.lowercased()) < ($1.detail == "Removes a program" ? 1 : 0, $1.title.lowercased()) }
    }
}
