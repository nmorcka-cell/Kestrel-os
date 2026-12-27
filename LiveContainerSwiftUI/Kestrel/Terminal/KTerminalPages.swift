import SwiftUI
import UniformTypeIdentifiers

// MARK: - Software

/// Things worth installing, each with one tap. They come from Alpine's own
/// packages, and every one was tried in the engine's tests or needs nothing
/// the emulator lacks.
@available(iOS 26.0, *)
struct KTerminalSoftware: Identifiable {
    let name: String
    let text: String
    let symbol: String
    let color: Color
    let packages: String
    var id: String { packages }
    /// The package that shows whether it is installed.
    var main: String { packages.split(separator: " ").first.map(String.init) ?? packages }

    static let groups: [(String, [KTerminalSoftware])] = [
        ("Code", [
            .init(name: "Python", text: "Python 3 with pip", symbol: "chevron.left.forwardslash.chevron.right", color: .blue, packages: "python3 py3-pip"),
            .init(name: "C and C++", text: "GCC, make and the usual tools", symbol: "hammer.fill", color: .gray, packages: "build-base"),
            .init(name: "QuickJS", text: "JavaScript, with the qjs command", symbol: "j.square.fill", color: .yellow, packages: "quickjs"),
            .init(name: "Lua", text: "A small, quick language", symbol: "moon.fill", color: .indigo, packages: "lua5.4"),
            .init(name: "Ruby", text: "Ruby with irb", symbol: "diamond.fill", color: .red, packages: "ruby"),
            .init(name: "Perl", text: "For text and scripts", symbol: "text.word.spacing", color: .teal, packages: "perl"),
            .init(name: "Git", text: "Versions of your code", symbol: "arrow.triangle.branch", color: .orange, packages: "git")
        ]),
        ("Network", [
            .init(name: "SSH", text: "Connect to other computers", symbol: "network", color: .green, packages: "openssh-client"),
            .init(name: "curl and wget", text: "Download from the web", symbol: "arrow.down.circle.fill", color: .blue, packages: "curl wget"),
            .init(name: "rsync", text: "Copy folders between computers", symbol: "arrow.triangle.2.circlepath", color: .cyan, packages: "rsync"),
            .init(name: "DNS tools", text: "dig and nslookup", symbol: "globe", color: .purple, packages: "bind-tools")
        ]),
        ("Files and text", [
            .init(name: "nano", text: "An easy text editor", symbol: "pencil.line", color: .yellow, packages: "nano"),
            .init(name: "Vim", text: "A powerful text editor", symbol: "keyboard.fill", color: .green, packages: "vim"),
            .init(name: "tmux", text: "Split one tab into several", symbol: "rectangle.split.2x1.fill", color: .mint, packages: "tmux"),
            .init(name: "htop", text: "See what is running", symbol: "chart.bar.fill", color: .pink, packages: "htop"),
            .init(name: "Midnight Commander", text: "A file manager with two sides", symbol: "folder.fill", color: .blue, packages: "mc"),
            .init(name: "7-Zip and unzip", text: "Open and make archives", symbol: "doc.zipper", color: .brown, packages: "7zip zip unzip"),
            .init(name: "jq", text: "Read and change JSON", symbol: "curlybraces", color: .orange, packages: "jq"),
            .init(name: "SQLite", text: "Small databases", symbol: "cylinder.split.1x2.fill", color: .cyan, packages: "sqlite"),
            .init(name: "Bash", text: "The shell most guides use", symbol: "terminal.fill", color: .gray, packages: "bash")
        ])
    ]
}

@available(iOS 26.0, *)
struct KTerminalSoftwarePage: View {
    @Environment(\.dismiss) private var dismiss
    @State private var installed: Set<String>?
    @State private var problem: String?
    @State private var search = ""

    var body: some View {
        List {
            Section {
                HStack {
                    TextField("Search all of Alpine's packages", text: $search)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit(find)
                    Button("Search", action: find).disabled(search.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } footer: {
                Text("Results open in a tab. Then type apk add and the name.")
            }
            ForEach(KTerminalSoftware.groups, id: \.0) { group in
                Section(group.0) {
                    ForEach(group.1) { item in row(item) }
                }
            }
        }
        .navigationTitle("Software")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        .task { await check() }
        .alert("Couldn't Check", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func row(_ item: KTerminalSoftware) -> some View {
        HStack(spacing: 12) {
            KSymbolTile(symbol: item.symbol, color: item.color)
            VStack(alignment: .leading) {
                Text(item.name)
                Text(item.text).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            if let installed {
                if installed.contains(item.main) {
                    Menu("Installed") {
                        Button("Remove", role: .destructive) {
                            run("apk del \(item.packages)", title: "Remove \(item.name)")
                        }
                    }
                    .font(.footnote).foregroundStyle(.secondary)
                } else {
                    Button("Get") { run("apk add --update-cache \(item.packages)", title: "Install \(item.name)") }
                        .buttonStyle(.bordered).buttonBorderShape(.capsule)
                }
            } else {
                ProgressView()
            }
        }
    }

    private func run(_ command: String, title: String) {
        KTerminals.shared.run("echo '# \(command)'\n\(command)", title: title)
        dismiss()
    }

    private func find() {
        let words = search.trimmingCharacters(in: .whitespaces)
        guard !words.isEmpty else { return }
        KTerminals.shared.run("apk update -q; apk search -v -d \(KTerminals.quote(words)) | head -n 200", title: "Search \(words)")
        dismiss()
    }

    private func check() async {
        do {
            let result = try await KLinux.shared.run("apk info 2>/dev/null")
            installed = Set(result.output.split(whereSeparator: \.isNewline).map(String.init))
        } catch {
            installed = []
            problem = error.localizedDescription
        }
    }
}

// MARK: - Saved commands

struct KTerminalSnippet: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var command: String

    static let starters: [KTerminalSnippet] = [
        .init(name: "Update everything", command: "apk update && apk upgrade"),
        .init(name: "Go to Kestrel Files", command: "cd /mnt/kestrel && ls"),
        .init(name: "Share this folder as a web page", command: "python3 -m http.server 8000"),
        .init(name: "Space used here", command: "du -sh * | sort -h")
    ]
}

@available(iOS 26.0, *)
struct KTerminalSnippetsPage: View {
    @Environment(\.dismiss) private var dismiss
    @State private var items = KStore.load([KTerminalSnippet].self, from: "terminal-snippets.json") ?? KTerminalSnippet.starters
    @State private var editing: KTerminalSnippet?

    var body: some View {
        List {
            ForEach(items) { item in
                Button { use(item) } label: {
                    VStack(alignment: .leading) {
                        Text(item.name).foregroundStyle(.primary)
                        Text(item.command).font(.footnote.monospaced()).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { items.removeAll { $0.id == item.id } }
                    Button("Edit") { editing = item }
                }
                .contextMenu { Button("Edit", systemImage: "pencil") { editing = item } }
            }
            .onMove { items.move(fromOffsets: $0, toOffset: $1) }
            Button("New Command", systemImage: "plus") { editing = KTerminalSnippet(name: "", command: "") }
        }
        .navigationTitle("Saved Commands")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        .onChange(of: items) { _, list in KStore.save(list, to: "terminal-snippets.json") }
        .sheet(item: $editing) { item in
            KTerminalSnippetEditor(item: item) { changed in
                if let index = items.firstIndex(where: { $0.id == changed.id }) { items[index] = changed }
                else { items.append(changed) }
            }
        }
    }

    /// Types the command, without pressing Return, so it can be checked first.
    private func use(_ item: KTerminalSnippet) {
        let terminals = KTerminals.shared
        if let tab = terminals.current, tab.status == .running { tab.type(item.command) }
        else { terminals.run(item.command, title: item.name) }
        dismiss()
    }
}

@available(iOS 26.0, *)
private struct KTerminalSnippetEditor: View {
    @State var item: KTerminalSnippet
    let save: (KTerminalSnippet) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $item.name)
                TextField("Command", text: $item.command, axis: .vertical)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .navigationTitle("Command")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if item.name.isEmpty { item.name = item.command }
                        save(item)
                        dismiss()
                    }
                    .disabled(item.command.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

// MARK: - Servers

struct KTerminalServer: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var host = ""
    var user = "root"
    var port = 22

    /// Letters a host or user name can have; anything else could end up as a command.
    static func isSafe(_ text: String) -> Bool {
        !text.isEmpty && !text.hasPrefix("-") && text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-:%".contains($0)) }
    }
    var isValid: Bool { Self.isSafe(host) && Self.isSafe(user) && (1...65535).contains(port) }
}

@available(iOS 26.0, *)
struct KTerminalServersPage: View {
    @Environment(\.dismiss) private var dismiss
    @State private var items = KStore.load([KTerminalServer].self, from: "terminal-servers.json") ?? []
    @State private var editing: KTerminalServer?

    var body: some View {
        List {
            Section {
                ForEach(items) { item in
                    Button { connect(item) } label: {
                        HStack(spacing: 12) {
                            KSymbolTile(symbol: "server.rack", color: .green)
                            VStack(alignment: .leading) {
                                Text(item.name.isEmpty ? item.host : item.name).foregroundStyle(.primary)
                                Text("\(item.user)@\(item.host)\(item.port == 22 ? "" : ":\(item.port)")")
                                    .font(.footnote.monospaced()).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .swipeActions {
                        Button("Delete", role: .destructive) { items.removeAll { $0.id == item.id } }
                        Button("Edit") { editing = item }
                    }
                    .contextMenu { Button("Edit", systemImage: "pencil") { editing = item } }
                }
                Button("New Server", systemImage: "plus") { editing = KTerminalServer() }
            } footer: {
                Text("Opens an SSH connection in a tab. The server asks for your password there; Kestrel OS doesn't save it. To sign in without one, make a key with ssh-keygen and copy it with ssh-copy-id.")
            }
        }
        .navigationTitle("Servers")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        .onChange(of: items) { _, list in KStore.save(list, to: "terminal-servers.json") }
        .sheet(item: $editing) { item in
            KTerminalServerEditor(item: item) { changed in
                if let index = items.firstIndex(where: { $0.id == changed.id }) { items[index] = changed }
                else { items.append(changed) }
            }
        }
    }

    private func connect(_ item: KTerminalServer) {
        guard item.isValid else { editing = item; return }
        KTerminals.shared.run("""
        command -v ssh >/dev/null || { echo 'Installing ssh first…'; apk add --update-cache openssh-client; }
        ssh -p \(item.port) \(item.user)@\(item.host)
        """, title: item.name.isEmpty ? item.host : item.name)
        dismiss()
    }
}

@available(iOS 26.0, *)
private struct KTerminalServerEditor: View {
    @State var item: KTerminalServer
    let save: (KTerminalServer) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name (optional)", text: $item.name)
                Section {
                    TextField("Address, like 192.168.1.20", text: $item.host)
                    TextField("User", text: $item.user)
                    TextField("Port", value: $item.port, format: .number.grouping(.never)).keyboardType(.numberPad)
                } footer: {
                    if !item.host.isEmpty && !item.isValid { Text("The address and user can only have letters, numbers, dots, dashes and underscores.") }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            }
            .navigationTitle("Server")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(item); dismiss() }.disabled(!item.isValid)
                }
            }
        }
    }
}

// MARK: - Settings

@available(iOS 26.0, *)
struct KTerminalSettingsPage: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var linux = KLinux.shared
    @AppStorage(KTerminalPrefs.theme) private var theme = "night"
    @AppStorage(KTerminalPrefs.size) private var size = 14.0
    @AppStorage(KTerminalPrefs.font) private var font = 0
    @AppStorage(KTerminalPrefs.cursor) private var cursor = 0
    @AppStorage(KTerminalPrefs.blink) private var blink = true
    @AppStorage(KTerminalPrefs.meta) private var meta = true
    @AppStorage(KTerminalPrefs.keyRow) private var keyRow = true
    @State private var guestShell = !LCUtils.appGroupUserDefault.bool(forKey: "KestrelGuestLinuxOff")
    @State private var confirmErase = false
    @State private var picking = false
    @State private var message: String?

    var body: some View {
        Form {
            Section("Theme") {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(KTerminalTheme.all) { item in swatch(item) }
                    }
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.hidden)
            }
            Section {
                HStack {
                    Text("Text Size")
                    Slider(value: $size, in: 7...32, step: 1)
                    Text("\(Int(size))").monospacedDigit().foregroundStyle(.secondary)
                }
                Picker("Font", selection: $font) {
                    ForEach(KTerminalPrefs.fonts.indices, id: \.self) { Text(KTerminalPrefs.fonts[$0]).tag($0) }
                }
                Picker("Cursor", selection: $cursor) {
                    Text("Block").tag(0)
                    Text("Bar").tag(1)
                    Text("Underline").tag(2)
                }
                Toggle("Blinking Cursor", isOn: $blink)
            } footer: {
                Text("You can also pinch the terminal to change the text size.")
            }
            Section {
                Toggle("Give Terminal Apps a Shell", isOn: Binding(get: { guestShell }, set: { isOn in
                    guestShell = isOn
                    LCUtils.appGroupUserDefault.set(!isOn, forKey: "KestrelGuestLinuxOff")
                }))
            } footer: {
                Text("Terminal apps made for jailbroken iPads, like NewTerm, can't start a shell in a normal app. When iPadOS says no, they get one in this Linux instead. Turn it off if such an app misbehaves.")
            }
            Section("Keyboard") {
                Toggle("Row of Extra Keys", isOn: $keyRow)
                Toggle("Option Key Works as Alt", isOn: $meta)
            }
            Section {
                LabeledContent("Space Used", value: linux.size.map { $0.formatted(.byteCount(style: .file)) } ?? "…")
                Button("Back Up to Kestrel Files") { backUp() }.disabled(!linux.canReplace)
                Button("Restore or Use Another System…") { picking = true }.disabled(!linux.canReplace)
                Button("Erase Linux", role: .destructive) { confirmErase = true }.disabled(!linux.canReplace)
            } header: {
                Text("Linux")
            } footer: {
                Text(linux.canReplace
                     ? "Restore takes a backup, or the root filesystem of another 32-bit x86 Linux as a .tar.gz. It replaces what is there now."
                     : "Linux is in use. To back up, restore or erase it, close Kestrel OS, open it again and come here before opening a tab.")
            }
        }
        .navigationTitle("Terminal Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        .onAppear { linux.refresh(); linux.measure() }
        .onChange(of: [theme, "\(size)", "\(font)", "\(cursor)", "\(blink)", "\(meta)", "\(keyRow)"]) { _, _ in
            KTerminals.shared.applyLook()
        }
        .confirmationDialog("Erase Linux?", isPresented: $confirmErase, titleVisibility: .visible) {
            Button("Erase", role: .destructive) {
                do { try linux.erase(); message = "Linux was erased. Opening a tab sets up a clean one." }
                catch { message = error.localizedDescription }
            }
        } message: {
            Text("Everything in Linux goes, including installed software and files outside /mnt/kestrel. Kestrel Files stay.")
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.gzip, UTType(filenameExtension: "tgz") ?? .gzip, .archive]) { result in
            guard case .success(let url) = result else { return }
            Task {
                do { try await linux.restore(url); message = "Done. Open a tab to use it." }
                catch { message = error.localizedDescription }
            }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func backUp() {
        Task {
            do { message = "Saved \(try await linux.backUp().lastPathComponent) in Kestrel Files." }
            catch { message = error.localizedDescription }
        }
    }

    private func swatch(_ item: KTerminalTheme) -> some View {
        Button { theme = item.id } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    ForEach([1, 2, 3, 4, 5, 6], id: \.self) { i in
                        Circle().fill(KTerminalTheme.color(item.ansi[i])).frame(width: 9, height: 9)
                    }
                }
                Text("~ $ ls").font(.caption.monospaced()).foregroundStyle(KTerminalTheme.color(item.foreground))
                Text(item.name).font(.caption2.weight(.semibold)).foregroundStyle(KTerminalTheme.color(item.foreground))
            }
            .padding(12)
            .frame(width: 122, alignment: .leading)
            .background(KTerminalTheme.color(item.background), in: .rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(theme == item.id ? Color.accentColor : .primary.opacity(0.15), lineWidth: theme == item.id ? 3 : 1) }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(theme == item.id ? .isSelected : [])
    }
}

// MARK: - What it can and can't do

@available(iOS 26.0, *)
struct KTerminalAboutPage: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                line("checkmark.circle.fill", .green, "Install software with apk from Alpine's thousands of packages.")
                line("checkmark.circle.fill", .green, "Write and run code, such as Python, C, Lua, Ruby and shell scripts.")
                line("checkmark.circle.fill", .green, "Use Git and SSH, and download from the web.")
                line("checkmark.circle.fill", .green, "Read and change your Kestrel Files, in /mnt/kestrel.")
                line("checkmark.circle.fill", .green, "Run a small web server and see it in Glide at http://localhost.")
            } header: { Text("It can") }
            Section {
                line("xmark.circle.fill", .red, "Change iPadOS, its Lock Screen or its passcode. It isn't a jailbreak, and no app can do one here.")
                line("xmark.circle.fill", .red, "See other apps' files, or your iPad outside Kestrel OS. Being root only counts inside Linux.")
                line("questionmark.circle.fill", .orange, "Run every program. Some that write machine code as they go, like Java and Node, can crash on the emulator. For JavaScript, QuickJS works.")
                line("xmark.circle.fill", .red, "Run iPad, Mac or Windows programs, or 64-bit Linux ones.")
                line("xmark.circle.fill", .red, "Keep going while the iPad is locked, another app is in front, or you open an app from Kestrel's Home Screen.")
            } header: { Text("It can't") }
            Section {
                Text("iPadOS doesn't let apps make machine code, so Linux runs on an emulator, one instruction at a time. Everyday commands feel quick. Big builds can take many times longer than on a computer.")
            } header: { Text("Speed") }
            Section {
                if case .success(let engine) = KLinuxEngine.shared { LabeledContent("Emulator", value: "iSH \(engine.version)") }
                Text("Linux programs run on iSH by Theodore Dubois and contributors (GPL-3.0). The screen is SwiftTerm by Miguel de Icaza (MIT). The system is Alpine Linux.")
                    .font(.footnote).foregroundStyle(.secondary)
            } header: { Text("Made with") }
        }
        .navigationTitle("What Terminal Can Do")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }

    private func line(_ symbol: String, _ color: Color, _ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: symbol).foregroundStyle(color) }
    }
}
