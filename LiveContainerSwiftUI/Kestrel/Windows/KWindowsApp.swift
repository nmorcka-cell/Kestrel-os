import CryptoKit
import SwiftUI

/// The extension that turns JIT on from outside the app. Only the .ipa with JIT
/// in its name has it, and only if SideStore kept it.
enum KJITHelper {
    static var isInstalled: Bool {
        guard let folder = Bundle.main.builtInPlugInsPath else { return false }
        return FileManager.default.fileExists(atPath: folder + "/LiveProcess.appex/Info.plist")
    }
}

/// Casement: runs Windows programs (.exe, .msi) with Wine. The engine is a
/// separate download that Kestrel runs like any other app; this page gets it,
/// sets up its JIT, and says plainly what is still missing.
@available(iOS 26.0, *)
@MainActor
@Observable
final class KWindowsSetup {
    static let shared = KWindowsSetup()
    static let bundleID = "org.kestrelos.casement"
    static let engine = "https://github.com/nmorcka-cell/Kestrel-os/releases/download/casement-1/Casement.ipa"
    /// The JIT script the engine came with when this version of Kestrel was
    /// made. Another script is never handed to the JIT helper.
    static let scriptSHA256 = "ee8cbf3982dea869f189a93b76a3b964de2dfb89b156955485eafd7b04d9f3ab"

    var problem: String?
    var working = false

    /// The installed engine, if there is one.
    var app: LCAppModel? {
        let model = DataManager.shared.model
        return (model.apps + model.hiddenApps).first { $0.appInfo.bundleIdentifier() == Self.bundleID }
    }

    /// The small extension that turns JIT on from outside the app.
    var hasHelper: Bool { KJITHelper.isInstalled }
    var usesBuiltInJIT: Bool { JITEnablerType.current == .BuiltIn && ZCJITModule.isAvailable }
    var hasPairingFile: Bool { ZCJITSpawner.pairingFilePath(withSource: nil) != nil }
    var ready: Bool { hasHelper && usesBuiltInJIT && hasPairingFile && app != nil }

    func useBuiltInJIT() {
        if !ZCJITModule.isAvailable { _ = ZCJITModule.restore() }
        guard ZCJITModule.isAvailable else {
            problem = ZCJITModule.lastError ?? "Kestrel's JIT module couldn't be turned on. Open Settings, then JIT."
            return
        }
        LCUtils.appGroupUserDefault.set(JITEnablerType.BuiltIn.rawValue, forKey: JITEnablerType.storageKey)
    }

    func getEngine() async {
        guard let installer = KSignQueue.shared.installer else {
            problem = "Kestrel's installer isn't ready. Open the Home Screen once, then try again."
            return
        }
        working = true
        defer { working = false }
        await installer.installFromUrl(urlStr: Self.engine, expectedBundleIdentifier: Self.bundleID)
        adopt()
    }

    /// Gives the engine what it needs to start: JIT with its own script, and
    /// the whole screen. Safe to call again.
    @discardableResult
    func adopt() -> Bool {
        guard let app else { return false }
        let script = URL(fileURLWithPath: app.appInfo.bundlePath() ?? "").appendingPathComponent("madeira-jit.js")
        guard let data = try? Data(contentsOf: script) else {
            problem = "This copy of Casement is missing its JIT script. Get it again from here."
            return false
        }
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard digest == Self.scriptSHA256 else {
            problem = "This copy of Casement has a different JIT script than Kestrel expects, so it won't be used. Get it again from here, or update Kestrel OS."
            return false
        }
        let text = data.base64EncodedString()
        if !app.uiIsJITNeeded { app.uiIsJITNeeded = true }
        if app.jitLaunchScriptJs != text { app.jitLaunchScriptJs = text }
        if app.uiIsMultitaskModeSpecificed != .no { app.uiIsMultitaskModeSpecificed = .no }
        return true
    }

    func open() async {
        guard adopt(), let app else { return }
        do {
            try await app.runApp(multitask: false)
        } catch {
            problem = error.localizedDescription
        }
    }
}

@available(iOS 26.0, *)
struct KWindowsApp: View {
    @State private var setup = KWindowsSetup.shared
    @State private var tick = 0
    @State private var importing = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    KPageHeader(title: "Casement", text: "Runs Windows programs inside Kestrel OS. It has a real command line, installs .exe and .msi files, and has no copy of Windows in it.",
                                symbol: "macwindow.on.rectangle", color: .orange)
                }
                .listRowBackground(Color.clear)

                Section {
                    step("JIT helper", done: setup.hasHelper,
                         detail: setup.hasHelper ? "In this copy of Kestrel OS" : "This copy of Kestrel OS was installed without it. Install the Kestrel OS download with JIT in its name, and keep the app extensions when SideStore asks.")
                    step("Built-in JIT", done: setup.usesBuiltInJIT, detail: setup.usesBuiltInJIT ? "On" : "Kestrel's own JIT has to be the chosen one.") {
                        Button("Turn On") { setup.useBuiltInJIT(); tick += 1 }.buttonStyle(.bordered)
                    }
                    step("Pairing file", done: setup.hasPairingFile, detail: setup.hasPairingFile ? "Found" : "The same file SideStore uses.") {
                        Button("Import") { importing = true }.buttonStyle(.bordered)
                    }
                    step("Casement", done: setup.app != nil, detail: setup.app != nil ? "Installed" : "A separate download, so Kestrel OS stays small.") {
                        if setup.working { ProgressView() } else {
                            Button("Get") { Task { await setup.getEngine(); tick += 1 } }.buttonStyle(.bordered)
                        }
                    }
                } header: { Text("Setup") } footer: {
                    Text("Connect LocalDevVPN before you open Casement. JIT needs it each time.")
                }
                .id(tick)

                Section {
                    Button {
                        Task { await setup.open() }
                    } label: {
                        Label("Open Casement", systemImage: "terminal").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(!setup.ready)
                } footer: {
                    Text("It takes the whole screen. To come back, close Kestrel OS and open it again. Windows programs from places you don't know can be harmful, so run only ones you trust.")
                }
                .listRowBackground(Color.clear)
            }
            .navigationTitle("Casement")
            .navigationBarTitleDisplayMode(.inline)
            .kPage()
            .onAppear { if setup.app != nil { setup.adopt() } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.item]) { result in
                if case .success(let url) = result { setup.problem = ZCJITModule.importPairingFile(from: url) }
                tick += 1
            }
            .alert("Casement", isPresented: Binding(get: { setup.problem != nil }, set: { if !$0 { setup.problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(setup.problem ?? "") }
        }
    }

    private func step(_ title: String, done: Bool, detail: String, @ViewBuilder action: () -> some View = { EmptyView() }) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle.dashed")
                .font(.title3).foregroundStyle(done ? .green : .orange)
                .accessibilityLabel(done ? "Done" : "Not done")
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            if !done { action() }
        }
    }
}
