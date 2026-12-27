//
//  KCodeApp.swift
//  Kestrel OS
//
//  Codepad: write code and text in Kestrel Files, and run it in Linux.
//
import SwiftUI
import UniformTypeIdentifiers

/// A file open in Codepad.
@available(iOS 26.0, *)
@MainActor
final class KCodeFile: ObservableObject, Identifiable {
    let url: URL
    nonisolated var id: URL { url }
    @Published private(set) var text: String
    @Published var language: KCodeLanguage
    @Published private(set) var isSaved = true
    @Published var problem: String?
    private var saving: Task<Void, Never>?
    private var seen: Date?

    init(_ url: URL) throws {
        let size = (try url.resourceValues(forKeys: [.fileSizeKey])).fileSize ?? 0
        guard size < 3_000_000 else { throw KLinuxError(text: "This file is too big for Codepad (over 3 MB).") }
        let data = try Data(contentsOf: url)
        guard !data.prefix(4000).contains(0), let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw KLinuxError(text: "This isn't a text file.")
        }
        self.url = url
        self.text = text
        language = .of(url)
        seen = Self.changed(url)
    }

    private static func changed(_ url: URL) -> Date? {
        var fresh = url
        fresh.removeAllCachedResourceValues()
        return try? fresh.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    func typed(_ new: String) {
        guard new != text else { return }
        text = new
        isSaved = false
        saving?.cancel()
        saving = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 900_000_000)
            if !Task.isCancelled { self?.save() }
        }
    }

    func save() {
        saving?.cancel()
        guard !isSaved else { return }
        do {
            // Written in place, so a program in Linux that has it open sees it.
            try Data(text.utf8).write(to: url)
            isSaved = true
            seen = Self.changed(url)
            problem = nil
        } catch {
            problem = "Couldn't save: \(error.localizedDescription)"
        }
    }

    /// Reads it again when something else changed it and nothing here is unsaved.
    func refresh() {
        guard isSaved, let now = Self.changed(url), now != seen, let data = try? Data(contentsOf: url) else { return }
        seen = now
        text = String(decoding: data, as: UTF8.self)
    }
}

@available(iOS 26.0, *)
@MainActor
final class KCodeStore: ObservableObject {
    static let shared = KCodeStore()
    static let key = "app.code.open"
    @Published private(set) var files: [KCodeFile] = []

    private init() {
        let root = KStore.folder("Files")
        for path in UserDefaults.standard.stringArray(forKey: Self.key) ?? [] {
            if let file = try? KCodeFile(root.appendingPathComponent(path)) { files.append(file) }
        }
    }

    func open(_ url: URL) throws -> KCodeFile {
        let clean = url.standardizedFileURL
        if let file = files.first(where: { $0.url.path == clean.path }) { file.refresh(); return file }
        let file = try KCodeFile(clean)
        files.append(file)
        remember()
        return file
    }

    func close(_ file: KCodeFile) {
        file.save()
        files.removeAll { $0.id == file.id }
        remember()
    }

    private func remember() {
        let root = KStore.folder("Files").standardizedFileURL.path + "/"
        UserDefaults.standard.set(files.compactMap { $0.url.path.hasPrefix(root) ? String($0.url.path.dropFirst(root.count)) : nil }, forKey: Self.key)
    }
}

@available(iOS 26.0, *)
struct KCodeApp: View {
    @Environment(\.kPayload) private var payload
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var os: OSState
    @ObservedObject private var store = KCodeStore.shared
    @StateObject private var handle = KCodeHandle()
    @AppStorage("app.code.size") private var fontSize = 15.0
    @AppStorage("app.code.wrap") private var wraps = true
    @State private var selected: URL?
    @State private var sheet: Sheet?
    @State private var problem: String?
    @State private var line = ""
    @State private var askLine = false
    @State private var importing = false
    @State private var showPreview = false

    enum Sheet: String, Identifiable {
        case new, open
        var id: String { rawValue }
    }

    private var file: KCodeFile? { store.files.first { $0.id == selected } ?? store.files.last }

    var body: some View {
        VStack(spacing: 0) {
            tabs
            Divider()
            if let file {
                KCodeFileView(file: file, handle: handle, fontSize: fontSize, wraps: wraps, showPreview: showPreview && canPreview(file))
                    .id(file.id)
            } else {
                ContentUnavailableView {
                    Label("Codepad", systemImage: "chevron.left.forwardslash.chevron.right")
                } description: {
                    Text("Write code or text in Kestrel Files. Python, shell scripts, JavaScript, C and more can run in Terminal's Linux.")
                } actions: {
                    Button("New File") { sheet = .new }.buttonStyle(.glassProminent)
                    Button("Open a File") { sheet = .open }
                }
            }
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .new: KCodeNewFile { show($0) }
            case .open: KCodePicker { show($0) }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.text, .sourceCode, .data]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let copy = KStore.uniqueURL(in: KStore.folder("Files"), name: url.lastPathComponent)
            do { try FileManager.default.copyItem(at: url, to: copy); show(copy) } catch { problem = error.localizedDescription }
        }
        .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) { Button("OK", role: .cancel) {} }
        .alert("Go to Line", isPresented: $askLine) {
            TextField("Line number", text: $line).keyboardType(.numberPad)
            Button("Go") { if let number = Int(line) { handle.view?.jump(to: number) }; line = "" }
            Button("Cancel", role: .cancel) { line = "" }
        }
        .onChange(of: payload, initial: true) { _, payload in
            if let payload, payload.hasPrefix("file:") { show(URL(fileURLWithPath: String(payload.dropFirst(5)))) }
        }
        .onChange(of: scenePhase) { _, phase in
            for file in store.files { if phase == .active { file.refresh() } else { file.save() } }
        }
        .onDisappear { store.files.forEach { $0.save() } }
    }

    private func show(_ url: URL) {
        do { selected = try store.open(url).id } catch { problem = error.localizedDescription }
    }

    private func canPreview(_ file: KCodeFile) -> Bool { file.language.id == "markdown" }

    private var tabs: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(store.files) { item in
                        KCodeTab(file: item, isSelected: item.id == file?.id) { selected = item.id } close: { store.close(item) }
                    }
                }
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
            if let file {
                if file.language.id == "html" {
                    Button("Open in Glide", systemImage: "play.fill") { file.save(); os.open(.browser, payload: file.url.absoluteString, newWindow: true) }
                } else if canPreview(file) {
                    Button(showPreview ? "Edit" : "Preview", systemImage: showPreview ? "pencil" : "eye") { withAnimation { showPreview.toggle() } }
                } else if file.language.run != nil {
                    Button("Run", systemImage: "play.fill") { run(file) }
                        .keyboardShortcut("r", modifiers: .command)
                }
            }
            menu
        }
        .labelStyle(.iconOnly)
        .font(.body.weight(.medium))
        .padding(.horizontal, 12)
    }

    private var menu: some View {
        Menu("More", systemImage: "ellipsis.circle") {
            Button("New File", systemImage: "doc.badge.plus") { sheet = .new }.keyboardShortcut("n", modifiers: .command)
            Button("Open", systemImage: "folder") { sheet = .open }.keyboardShortcut("o", modifiers: .command)
            Button("Copy In From iPad", systemImage: "square.and.arrow.down") { importing = true }
            if let file {
                Divider()
                Button("Find and Replace", systemImage: "magnifyingglass") { handle.view?.findInteraction?.presentFindNavigator(showingReplace: true) }
                Button("Go to Line", systemImage: "arrow.right.to.line") { askLine = true }.keyboardShortcut("l", modifiers: .command)
                Button("Comment Lines", systemImage: "number") { handle.view?.toggleComment() }.disabled(file.language.lineComment == nil)
                Picker("Language", systemImage: "curlybraces", selection: Binding(get: { file.language }, set: { file.language = $0 })) {
                    ForEach(KCodeLanguage.all) { Text($0.name).tag($0) }
                }
                .pickerStyle(.menu)
                ShareLink(item: file.url)
            }
            Divider()
            Toggle("Wrap Long Lines", isOn: $wraps)
            Stepper("Text Size: \(Int(fontSize))", value: $fontSize, in: 9...30)
        }
    }

    /// Runs the file in Terminal. A missing language is offered as an install,
    /// typed out so it's clear what happens.
    private func run(_ file: KCodeFile) {
        file.save()
        let root = KStore.folder("Files").standardizedFileURL.path + "/"
        guard let run = file.language.run, let (program, package) = file.language.needs, file.url.path.hasPrefix(root) else {
            problem = "Only files in Kestrel Files can run."
            return
        }
        let path = KLinux.sharePath + "/" + file.url.path.dropFirst(root.count)
        let folder = (path as NSString).deletingLastPathComponent
        let name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        let script = """
        f=\(KTerminals.quote(path)); b=\(KTerminals.quote(name))
        command -v \(program) >/dev/null || { echo "\(package) isn't installed yet. Installing it with: apk add \(package)"; apk update && apk add \(package); }
        \(run)
        echo; echo "[Finished with code $?]"
        """
        KTerminals.shared.run(script, title: file.url.lastPathComponent, folder: folder)
        os.open(.terminal)
    }
}

@available(iOS 26.0, *)
private struct KCodeTab: View {
    @ObservedObject var file: KCodeFile
    let isSelected: Bool
    let select: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Button(action: select) {
                HStack(spacing: 6) {
                    if !file.isSaved { Circle().fill(.orange).frame(width: 6, height: 6) }
                    Text(file.url.lastPathComponent).lineLimit(1).font(.subheadline.weight(isSelected ? .semibold : .regular))
                }
            }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            Button("Close \(file.url.lastPathComponent)", systemImage: "xmark", action: close)
                .font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                .frame(width: 22, height: 22).contentShape(.circle)
        }
        .buttonStyle(.plain)
        .padding(.leading, 12).padding(.trailing, 4).padding(.vertical, 4)
        .background(.primary.opacity(isSelected ? 0.14 : 0.05), in: .capsule)
    }
}

@available(iOS 26.0, *)
private struct KCodeFileView: View {
    @ObservedObject var file: KCodeFile
    @ObservedObject var handle: KCodeHandle
    let fontSize: Double
    let wraps: Bool
    let showPreview: Bool

    var body: some View {
        VStack(spacing: 0) {
            if showPreview {
                ScrollView { KMarkdown(text: file.text).padding(20).frame(maxWidth: 760, alignment: .leading).frame(maxWidth: .infinity) }
            } else {
                KCodeEditor(file: file, fontSize: fontSize, wraps: wraps, handle: handle)
            }
            HStack {
                if let problem = file.problem { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) } else { Text(file.isSaved ? "Saved" : "Editing") }
                Spacer()
                Text(handle.place).monospacedDigit()
                Text(file.language.name)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
    }
}

/// Headings, lists, quotes, code and links. Enough to read a README.
@available(iOS 26.0, *)
struct KMarkdown: View {
    let text: String

    private enum Block: Hashable { case heading(Int, String), item(String), quote(String), code(String), rule, words(String) }

    private var blocks: [Block] {
        var out: [Block] = [], words: [String] = [], code: [String]?
        func flush() { if !words.isEmpty { out.append(.words(words.joined(separator: " "))); words = [] } }
        for raw in text.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") {
                if let done = code { out.append(.code(done.joined(separator: "\n"))); code = nil } else { flush(); code = [] }
                continue
            }
            if code != nil { code?.append(raw); continue }
            let hashes = line.prefix { $0 == "#" }.count
            if line.isEmpty { flush() }
            else if (1...6).contains(hashes), line.dropFirst(hashes).hasPrefix(" ") { flush(); out.append(.heading(hashes, String(line.dropFirst(hashes + 1)))) }
            else if line == "---" || line == "***" { flush(); out.append(.rule) }
            else if ["- ", "* ", "+ "].contains(where: line.hasPrefix) { flush(); out.append(.item("•  " + line.dropFirst(2))) }
            else if let dot = line.firstIndex(of: "."), dot != line.startIndex, line[..<dot].allSatisfy(\.isNumber), line[line.index(after: dot)...].hasPrefix(" ") { flush(); out.append(.item(line)) }
            else if line.hasPrefix(">") { flush(); out.append(.quote(line.dropFirst().trimmingCharacters(in: .whitespaces))) }
            else { words.append(line) }
        }
        if let code { out.append(.code(code.joined(separator: "\n"))) }
        flush()
        return out
    }

    private func rich(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .heading(let level, let text): Text(rich(text)).font(level == 1 ? .largeTitle.bold() : level == 2 ? .title2.bold() : .headline).padding(.top, 6)
                case .item(let text): Text(rich(text)).padding(.leading, 10)
                case .quote(let text): Text(rich(text)).italic().padding(.leading, 14).overlay(alignment: .leading) { Capsule().fill(.secondary.opacity(0.5)).frame(width: 3) }
                case .code(let text):
                    ScrollView(.horizontal) { Text(text).font(.callout.monospaced()).padding(12) }
                        .frame(maxWidth: .infinity, alignment: .leading).background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 12))
                case .rule: Divider()
                case .words(let text): Text(rich(text))
                }
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Name a new file, or start from a small example.
@available(iOS 26.0, *)
private struct KCodeNewFile: View {
    let done: (URL) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = "untitled.py"

    private static let starters: [(String, String, String, String)] = [
        ("Python", "hello.py", "chevron.left.forwardslash.chevron.right", "import platform\n\nname = \"Kestrel\"\nprint(f\"Hello from {name}!\")\nprint(\"Python\", platform.python_version(), \"on\", platform.machine())\n"),
        ("Shell script", "hello.sh", "terminal", "#!/bin/sh\n# Runs in Terminal's Alpine Linux.\necho \"Hello! Today is $(date +%A).\"\nls -lh /mnt/kestrel\n"),
        ("Web page", "index.html", "globe", "<!doctype html>\n<html>\n<head>\n  <meta name=\"viewport\" content=\"width=device-width\">\n  <title>My page</title>\n  <style>\n    body { font: 20px system-ui; display: grid; place-items: center; height: 90vh }\n  </style>\n</head>\n<body>\n  <h1>Hello!</h1>\n  <script>\n    document.querySelector('h1').onclick = e => e.target.textContent = 'You tapped me.'\n  </script>\n</body>\n</html>\n"),
        ("C program", "hello.c", "cpu", "#include <stdio.h>\n\nint main(void) {\n    puts(\"Hello from C!\");\n    return 0;\n}\n"),
        ("Notes in Markdown", "notes.md", "text.quote", "# My notes\n\n- First thing\n- **Bold** and *slanted* words\n\n> Tap the eye to see it laid out.\n")
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("File name", text: $name).autocorrectionDisabled().textInputAutocapitalization(.never).onSubmit { make(name, "") }
                } header: { Text("Empty File") } footer: { Text("The ending picks the language, like .py or .js. It is saved in Kestrel Files.") }
                Section("Start From an Example") {
                    ForEach(Self.starters, id: \.1) { title, file, symbol, text in
                        Button { make(file, text) } label: { Label { VStack(alignment: .leading) { Text(title); Text(file).font(.caption).foregroundStyle(.secondary) } } icon: { Image(systemName: symbol) } }
                    }
                }
            }
            .navigationTitle("New File")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Create") { make(name, "") }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func make(_ name: String, _ text: String) {
        let clean = name.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/", with: "-")
        guard !clean.isEmpty, clean != ".", clean != ".." else { return }
        let url = KStore.uniqueURL(in: KStore.folder("Files"), name: clean)
        guard (try? Data(text.utf8).write(to: url)) != nil else { return }
        dismiss()
        done(url)
    }
}

/// The text files in Kestrel Files, newest first.
@available(iOS 26.0, *)
private struct KCodePicker: View {
    let done: (URL) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var files: [URL] = []
    @State private var search = ""

    private var shown: [URL] { search.isEmpty ? files : files.filter { $0.path.localizedCaseInsensitiveContains(search) } }

    var body: some View {
        NavigationStack {
            List(shown, id: \.self) { url in
                Button { dismiss(); done(url) } label: {
                    VStack(alignment: .leading) {
                        Text(url.lastPathComponent)
                        Text(url.deletingLastPathComponent().path.replacingOccurrences(of: KStore.root.path + "/", with: "")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .overlay { if shown.isEmpty { ContentUnavailableView("No Text Files", systemImage: "doc.text", description: Text("Make a new file, or copy one in from the iPad.")) } }
            .searchable(text: $search)
            .navigationTitle("Open")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .task { files = await Self.find() }
    }

    private nonisolated static func find() async -> [URL] {
        await Task.detached {
            guard let walker = FileManager.default.enumerator(at: KStore.folder("Files"), includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey], options: [.skipsHiddenFiles]) else { return [] }
            var found: [(URL, Date)] = []
            while let url = walker.nextObject() as? URL, found.count < 800 {
                let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey])
                guard values?.isRegularFile == true, KCodeLanguage.endings.contains(url.pathExtension.lowercased()) || url.pathExtension.isEmpty else { continue }
                found.append((url, values?.contentModificationDate ?? .distantPast))
            }
            return found.sorted { $0.1 > $1.1 }.map(\.0)
        }.value
    }
}
