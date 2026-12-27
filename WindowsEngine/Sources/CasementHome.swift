// SPDX-License-Identifier: GPL-3.0-or-later
// Casement's screens: the start page, adding installers, programs, parts and files.

import SwiftUI
import UniformTypeIdentifiers

private enum CasementLook {
    static let accent = Color(red: 0.95, green: 0.62, blue: 0.25)
    static let ink = Color(red: 0.07, green: 0.10, blue: 0.15)
    static let mono = Font.system(.subheadline, design: .monospaced)
}

struct CasementHome: View {
    /// Starts an entry through the engine (ContentView.playFromLibrary).
    var play: (LibraryEntry) -> Void

    @ObservedObject private var model = LibraryModel.shared
    @ObservedObject private var jit = LibraryJITState.shared
    @State private var packages: [CasementPackage] = []
    @State private var programs: [CasementProgram] = []
    @State private var picking = false
    @State private var pickingFolder = false
    @State private var adding: Double?
    @State private var problem: String?
    @State private var toRun: CasementRunRequest?
    @State private var showJITHelp = false
    @AppStorage("casement-warned") private var warned = false
    @State private var loading = true

    var body: some View {
        NavigationStack {
            List {
                Section { jitRow }
                Section {
                    Button(action: openTerminal) {
                        row("Open the terminal", "Type Windows commands and start .exe files", "terminal")
                    }
                }
                Section {
                    if let adding {
                        ProgressView(value: adding) { Text("Copying to drive C:") }
                    } else {
                        Menu {
                            Button("A file (.exe, .msi, .zip, .7z)", systemImage: "doc") { picking = true }
                            Button("A whole folder", systemImage: "folder") { pickingFolder = true }
                        } label: {
                            row("Add a program", "An installer, a .zip, or a folder with setup.exe inside", "plus.app")
                        }
                    }
                    ForEach(packages) { package in
                        NavigationLink {
                            CasementPackagePage(package: package, run: ask, removed: reload)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(package.name)
                                Text(package.programs.first.map { "Starts \($0.lastPathComponent)" } ?? "No program found inside")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: { Text("Install") } footer: {
                    Text("Each one is kept in its own folder in C:\\Installers, with all its files together.")
                }
                Section {
                    if loading { ProgressView() }
                    else if programs.isEmpty { Text("Programs you install show up here.").foregroundStyle(.secondary) }
                    ForEach(programs) { program in
                        Button { ask(program.file) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(program.title).foregroundStyle(.primary)
                                Text(program.detail).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: { Text("Programs") }
                Section {
                    NavigationLink { CasementPartsPage() } label: { row("Extra parts", "Runtimes and .NET that some programs need", "shippingbox") }
                    NavigationLink { CasementFilesPage() } label: { row("Drive C:", "Folders, and where to find your files", "internaldrive") }
                    NavigationLink { CasementAboutPage() } label: { row("About and credits", nil, "info.circle") }
                }
            }
            .navigationTitle(Casement.name)
            .refreshable { reload() }
        }
        .tint(CasementLook.accent)
        .preferredColorScheme(.dark)
        .task { reload() }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.item], allowsMultipleSelection: true) { add($0) }
        // A second importer needs a view of its own.
        .background(Color.clear.fileImporter(isPresented: $pickingFolder, allowedContentTypes: [.folder]) { add($0.map { [$0] }) })
        .sheet(item: $toRun) { request in
            CasementRunSheet(request: request, warned: $warned) { arguments in start(request.file, arguments) }
        }
        .sheet(isPresented: $showJITHelp) { CasementJITHelp() }
        .alert("That didn't work", isPresented: Binding(get: { problem != nil || model.error != nil },
                                                       set: { if !$0 { problem = nil; model.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(problem ?? model.error ?? "") }
    }

    private var jitRow: some View {
        Button { showJITHelp = true } label: {
            HStack(spacing: 14) {
                Image(systemName: jit.enabled ? "bolt.circle.fill" : "bolt.slash.circle")
                    .font(.title2).foregroundStyle(jit.enabled ? .green : .orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(jit.enabled ? "JIT is on" : "JIT is off").foregroundStyle(.primary)
                    Text(jit.enabled ? "Windows programs can run." : "Windows programs can't run until it is on. Tap for the steps.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func row(_ title: String, _ detail: String?, _ symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.title3).frame(width: 30).foregroundStyle(CasementLook.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.primary)
                if let detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }

    private func reload() {
        Task {
            let found = await Task.detached(priority: .userInitiated) { () -> ([CasementPackage], [CasementProgram]) in
                Casement.prepareDrive()
                return (CasementImporter.packages(), CasementPrograms.list())
            }.value
            packages = found.0; programs = found.1; loading = false
        }
    }

    private func add(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error): problem = error.localizedDescription
        case .success(let urls):
            guard !urls.isEmpty else { return }
            adding = 0
            Task {
                do {
                    let folder = try await Task.detached(priority: .userInitiated) {
                        try CasementImporter.add(urls) { part in Task { @MainActor in if adding != nil { adding = part } } }
                    }.value
                    adding = nil
                    reload()
                    let inside = await Task.detached { CasementImporter.programs(in: folder) }.value
                    if inside.isEmpty { problem = "The files are in C:\\Installers\\\(folder.lastPathComponent), but there is no .exe or .msi among them." }
                    else if inside.count == 1 { ask(inside[0]) }
                } catch {
                    adding = nil
                    problem = error.localizedDescription
                }
            }
        }
    }

    // MARK: Starting

    /// The engine can start only with JIT on, and once each time the app is open.
    private func ready() -> Bool {
        guard StikJITHelper.ready else { showJITHelp = true; return false }
        guard LibraryModel.sessionsThisRun == 0 else {
            problem = "Windows has already run since you opened Casement. Close Casement, open it again, and then start this."
            return false
        }
        return true
    }

    private func openTerminal() {
        guard ready() else { return }
        do {
            Casement.prepareDrive()
            try Casement.writeTerminal()
            play(Casement.entry(id: Casement.terminalID, title: "Terminal", batch: "terminal.bat"))
        } catch { problem = error.localizedDescription }
    }

    private func ask(_ file: URL) {
        guard ready() else { return }
        toRun = CasementRunRequest(file: file)
    }

    private func start(_ file: URL, _ arguments: String) {
        toRun = nil
        do {
            Casement.prepareDrive()
            try Casement.writeRun(file, arguments: arguments)
            let entry = Casement.entry(id: Casement.runID, title: file.deletingPathExtension().lastPathComponent, batch: "run.bat")
            // The sheet has to be gone before the engine takes the screen.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { play(entry) }
        } catch { problem = error.localizedDescription }
    }
}

struct CasementRunRequest: Identifiable {
    var file: URL
    var id: String { file.path }
}

/// The last look before a program starts, with the warning the first time.
private struct CasementRunSheet: View {
    var request: CasementRunRequest
    @Binding var warned: Bool
    var run: (String) -> Void
    @State private var arguments = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Program", value: request.file.lastPathComponent)
                    LabeledContent("Folder", value: Casement.windowsPath(request.file.deletingLastPathComponent()) ?? "")
                }
                Section {
                    TextField("Options, like /S (you can leave this empty)", text: $arguments)
                        .font(CasementLook.mono).autocorrectionDisabled().textInputAutocapitalization(.never)
                }
                Section {
                    Label("Windows programs from places you don't know can be harmful. This one will be able to read and change everything on drive C: and use the internet. Run it only if you trust where it came from.",
                          systemImage: "exclamationmark.shield")
                        .font(.footnote)
                }
            }
            .navigationTitle("Start this program?").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Start") { warned = true; run(arguments) } }
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct CasementPackagePage: View {
    var package: CasementPackage
    var run: (URL) -> Void
    var removed: () -> Void
    @State private var asking = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                if package.programs.isEmpty { Text("There is no .exe or .msi in this folder.").foregroundStyle(.secondary) }
                ForEach(package.programs, id: \.path) { url in
                    Button { run(url) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(url.lastPathComponent).foregroundStyle(.primary)
                            Text(String(url.deletingLastPathComponent().path.dropFirst(package.folder.path.count)).isEmpty ? "Top folder"
                                 : String(url.deletingLastPathComponent().path.dropFirst(package.folder.path.count + 1)))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: { Text("Pick what to start") } footer: { Text("The likely installer is first. It starts from inside its own folder.") }
            Section {
                Button("Delete these files", role: .destructive) { asking = true }
            } footer: { Text("This deletes the installer files you added. Programs that are already installed stay.") }
        }
        .navigationTitle(package.name)
        .confirmationDialog("Delete \(package.name)?", isPresented: $asking, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                try? FileManager.default.removeItem(at: package.folder)
                removed(); dismiss()
            }
        }
    }
}

private struct CasementJITHelp: View {
    @ObservedObject private var jit = LibraryJITState.shared
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(jit.enabled ? "JIT is on. Windows programs can run."
                         : "JIT lets an app run code it makes while it is open. Windows programs need it, and iPadOS allows it only with a helper.")
                }
                if !jit.enabled {
                    Section("Turn it on") {
                        Text("1. Use the Kestrel OS download that has the JIT helper. When SideStore asks about app extensions, keep them.")
                        Text("2. In Kestrel OS, open JIT, choose the built-in way and import your pairing file.")
                        Text("3. Connect LocalDevVPN.")
                        Text("4. Close Casement and open it again from Kestrel. JIT turns on while it opens.")
                    }
                }
                Section {
                    let e = EntitlementStatus.check()
                    LabeledContent("More memory", value: e.increasedMemory ? "On" : "Off")
                    LabeledContent("More address space", value: e.extendedVA ? "On" : "Off")
                } footer: { Text("Large programs may need both. They come from how Kestrel OS was signed.") }
            }
            .navigationTitle("JIT").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Extra parts

private struct CasementPartsPage: View {
    @ObservedObject private var vc = VCRedistModel.shared
    @ObservedObject private var mono = WineMonoModel.shared
    @ObservedObject private var gecko = WineGeckoModel.shared
    @State private var confirmVC = false
    private static let terms = URL(string: "https://visualstudio.microsoft.com/license-terms/vs2022-cruntime/")!

    var body: some View {
        List {
            Section {
                part("Visual C++ runtimes", "Many installers and games ask for these.", vc.status, vc.complete, vc.busy, vc.error) { confirmVC = true }
            } header: { Text("From Microsoft") } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your iPad downloads these from Microsoft's own site. Microsoft's license terms apply, and accepting them is up to you.")
                    Link("Read Microsoft's terms", destination: Self.terms)
                }
            }
            Section {
                part(".NET Framework (Wine Mono)", "The open replacement for .NET Framework programs.", mono.status, mono.installed, mono.busy, mono.error) { mono.install() }
                part("Web pages in programs (Wine Gecko)", "For installers and launchers that show a web page.", gecko.status, gecko.installed, gecko.busy, gecko.error) { gecko.install() }
            } header: { Text("Open source, from WineHQ") }
            Section {
                included(".msi installers", "Wine's own Windows Installer")
                included("DirectX 9, 10 and 11", "DXMT, drawn with Metal")
                included("Fonts", "Open fonts that match the usual Windows ones")
                included("Trusted websites list", "Mozilla's certificates")
            } header: { Text("Already in Casement") } footer: {
                Text("DirectX 12 isn't included, because it needs a converter from Apple that isn't open source. Some programs also check for newer .NET. Get that installer from Microsoft and add it like any other program.")
            }
        }
        .navigationTitle("Extra parts")
        .onAppear { vc.refresh(); gecko.refresh() }
        .confirmationDialog("Download from Microsoft?", isPresented: $confirmVC, titleVisibility: .visible) {
            Button("I accept Microsoft's terms, download") { vc.install() }
            Link("Read the terms first", destination: Self.terms)
        } message: { Text("About \(VCRedistPin.totalMegabytes) MB, straight from Microsoft.") }
    }

    private func part(_ title: String, _ detail: String, _ status: String, _ done: Bool, _ busy: Bool, _ error: String?,
                      add: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if busy { ProgressView() }
                else if done { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Installed") }
                else { Button("Add", action: add).buttonStyle(.bordered) }
            }
            Text(status).font(.caption).foregroundStyle(.secondary)
            if let error { Text(error).font(.caption).foregroundStyle(.orange) }
        }
    }

    private func included(_ title: String, _ detail: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Included")
        }
    }
}

// MARK: - Drive C:

private struct CasementFilesPage: View {
    @State private var name = ""
    @State private var made: String?
    @State private var folders: [String] = []

    var body: some View {
        List {
            Section {
                TextField("Folder name", text: $name).autocorrectionDisabled()
                Button("Make it in C:\\Games", action: make).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                if let made { Text(made).font(.caption).foregroundStyle(.secondary) }
            } header: { Text("New folder") } footer: {
                Text("Installers that let you choose where to install can use this folder. You can also type or browse to any other one.")
            }
            Section {
                ForEach(folders, id: \.self) { Text($0).font(CasementLook.mono) }
            } header: { Text("On drive C:") } footer: {
                Text("Files in Kestrel OS shows all of this as Drive C: (Casement). Desktop and Documents are in users, then \(Casement.user).")
            }
        }
        .navigationTitle("Drive C:")
        .onAppear(perform: load)
    }

    private func load() {
        Casement.prepareDrive()
        let list = (try? FileManager.default.contentsOfDirectory(atPath: Casement.drive.path)) ?? []
        folders = list.filter { !$0.hasPrefix(".") }.sorted { $0.lowercased() < $1.lowercased() }.map { "C:\\" + $0 }
    }

    private func make() {
        let plain = CasementImporter.plainName(name)
        do {
            try FileManager.default.createDirectory(at: Casement.drive.appendingPathComponent("Games/" + plain, isDirectory: true), withIntermediateDirectories: true)
            made = "Made C:\\Games\\\(plain)"
            name = ""
            load()
        } catch { made = error.localizedDescription }
    }
}

// MARK: - About

private struct CasementAboutPage: View {
    private var licenses: [URL] {
        ["legal", "licenses"].flatMap { folder in
            (try? FileManager.default.contentsOfDirectory(at: Bundle.main.bundleURL.appendingPathComponent(folder), includingPropertiesForKeys: nil)) ?? []
        }.filter { ["txt", "md", "rst", ""].contains($0.pathExtension.lowercased()) && !$0.hasDirectoryPath }
         .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    var body: some View {
        List {
            Section {
                Text("Casement \(Casement.version) runs Windows programs inside Kestrel OS. It has no copy of Windows in it. Wine provides the Windows parts.")
                Text("Its engine is Madeira 0.3.23 by Will Faust and contributors, changed for Kestrel OS on December 27, 2026: new screens, no accounts or stores, nothing sent to Madeira's servers, and no DirectX 12.")
                Link("Madeira's source", destination: URL(string: "https://github.com/willfaust/Madeira/tree/8416072d9d65e5169fd330f4893a329d017474bc")!)
                Link("Casement's source", destination: URL(string: "https://github.com/nmorcka-cell/Kestrel-os/tree/main/WindowsEngine")!)
            }
            Section("With thanks to") {
                Text("Wine, FEX-Emu, DXMT, LLVM, FreeType, GnuTLS, FFmpeg, Mesa, OpenAL Soft and StikJIT.")
                Link("Includes work from BCD by thebcd69", destination: URL(string: "https://github.com/thebcd69/bcd-games")!)
            }
            Section {
                ForEach(licenses, id: \.path) { url in
                    NavigationLink(url.lastPathComponent) {
                        ScrollView {
                            Text((try? String(contentsOf: url, encoding: .utf8)) ?? "").font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled).padding()
                        }
                        .navigationTitle(url.lastPathComponent).navigationBarTitleDisplayMode(.inline)
                    }
                }
            } header: { Text("Licenses") } footer: {
                Text("Casement is free software under the GNU General Public License, version 3. It comes with no warranty.")
            }
        }
        .navigationTitle("About")
    }
}
