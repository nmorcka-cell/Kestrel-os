// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI
import UniformTypeIdentifiers
import AVFAudio

// MARK: - Exit button

/// The floating exit button that sits over a running app. Its global switch
/// is the same app-group default that TweakLoader reads.
@available(iOS 26.0, *)
enum KExitButton {
    static var isOn: Bool {
        get {
            let shared = LCUtils.appGroupUserDefault
            return (shared.object(forKey: HomeButtonSetting.key) as? Bool) ?? true
        }
        set {
            LCUtils.appGroupUserDefault.set(newValue, forKey: HomeButtonSetting.key)
            if newValue { showInEveryApp() }
        }
    }

    /// 0 home bar line, 1 round button, 2 off. TweakLoader reads it.
    static var style: Int {
        get { (LCUtils.appGroupUserDefault.object(forKey: "KestrelHomeBarStyle") as? Int) ?? 0 }
        set {
            LCUtils.appGroupUserDefault.set(newValue, forKey: "KestrelHomeBarStyle")
            isOn = true
        }
    }

    /// Turns the button back on for every app that had it hidden.
    static func showInEveryApp() {
        let model = DataManager.shared.model
        for app in model.apps + model.hiddenApps where !app.uiShowsHomeButton {
            app.uiShowsHomeButton = true
        }
    }
}

@available(iOS 26.0, *)
struct KExitButtonSection: View {
    @State private var style = KExitButton.style
    @State private var islandOn = (LCUtils.appGroupUserDefault.object(forKey: "KestrelIslandOn") as? Bool) ?? true
    @State private var desktopButton = (LCUtils.appGroupUserDefault.object(forKey: "KestrelDesktopButton") as? Bool) ?? true
    @State private var restored = false

    var body: some View {
        Section {
            Picker("In Running Apps", selection: Binding(get: { style }, set: { value in
                style = value
                KExitButton.style = value
            })) {
                Text("Home Bar Line").tag(0)
                Text("Round Button").tag(1)
                Text("Off").tag(2)
            }
            Button {
                KExitButton.isOn = true
                restored = true
            } label: {
                Label(restored ? "Turned on in every app" : "Turn On in Every App", systemImage: "rectangle.bottomhalf.inset.filled")
            }
            Toggle("Round Button on the Home Screen", isOn: Binding(get: { desktopButton }, set: { on in
                desktopButton = on
                LCUtils.appGroupUserDefault.set(on, forKey: "KestrelDesktopButton")
                HostHomeButtonController.shared.refreshSurface()
            }))
            Toggle("Kestrel Island", isOn: Binding(get: { islandOn }, set: { on in
                islandOn = on
                LCUtils.appGroupUserDefault.set(on, forKey: "KestrelIslandOn")
            }))
        } header: {
            Text("Going Home")
        } footer: {
            Text("Home Bar Line: swipe up on the line at the bottom of an app to go home, or swipe up and hold to switch apps. Round Button: tap to go home, hold to close every app, double-tap to switch apps. Off: nothing shows. Kestrel Island: a small black pill at the top of an app with the time, battery or what is playing. Tap it for Home, Switch and Hide, or hold it to go home. Whatever you pick, a three-finger tap inside an app brings the round button back, and Control Center has an Exit Button control. Reopen an app after changing this.")
        }
    }
}

// MARK: - App manager

@available(iOS 26.0, *)
struct KAppManagerPage: View {
    @ObservedObject private var shared = DataManager.shared.model
    @State private var search = ""

    private var apps: [LCAppModel] {
        let all = shared.apps
        guard !search.isEmpty else { return all }
        return all.filter {
            $0.displayName.localizedCaseInsensitiveContains(search)
                || $0.appInfo.displayName().localizedCaseInsensitiveContains(search)
                || $0.appInfo.bundleIdentifier().localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        Section {
            if shared.apps.isEmpty {
                Text("No apps installed yet. Add an .ipa from Apps & Signing.")
                    .foregroundStyle(.secondary)
            }
            ForEach(apps, id: \.self) { app in
                NavigationLink {
                    KAppManagerDetail(app: app)
                } label: {
                    KAppManagerRow(app: app)
                }
            }
        } header: {
            Text("Installed Apps")
        } footer: {
            Text("Change an app's bundle ID, launch it with JIT, add tweaks, or export and clear its data.")
        }
        Section {
            TextField("Find an app", text: $search)
        }
    }
}

@available(iOS 26.0, *)
struct KAppManagerRow: View {
    @ObservedObject var app: LCAppModel

    var body: some View {
        HStack(spacing: 12) {
            HomeAppIconImage(app: app, isDark: false)
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(app.displayName)
                Text(app.appInfo.bundleIdentifier())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

@available(iOS 26.0, *)
struct KAppManagerDetail: View {
    @ObservedObject var app: LCAppModel
    @State private var newID = ""
    @State private var editingID = false
    @State private var idMessage: String?
    @State private var confirmClear = false
    @State private var dataMessage: String?
    @State private var exporting = false

    var body: some View {
        Form {
            Section {
                LabeledContent("Name", value: app.displayName)
                LabeledContent("Version", value: app.appInfo.version())
                LabeledContent("Bundle ID", value: app.appInfo.bundleIdentifier())
                if let original = app.appInfo.kestrelOriginalBundleIdentifier(), original != app.appInfo.bundleIdentifier() {
                    LabeledContent("Original ID", value: original)
                }
            }

            KGuestAppearance(app: app)
            Section {
                Button("Change Bundle ID") {
                    newID = app.appInfo.bundleIdentifier()
                    editingID = true
                }
                if let original = app.appInfo.kestrelOriginalBundleIdentifier(), original != app.appInfo.bundleIdentifier() {
                    Button("Restore Original Bundle ID") { changeID(to: original) }
                }
            } header: {
                Text("Bundle ID")
            } footer: {
                Text("A new bundle ID makes the app sign itself again the next time you open it, so your certificate has to be set up. Some apps check their own ID and may stop working, and sign-ins, purchases and iCloud tied to the old ID won't carry over. You can always restore the original.")
            }

            Section {
                Toggle("Launch with JIT", isOn: $app.uiIsJITNeeded)
                Toggle("Exit Button", isOn: $app.uiShowsHomeButton)
            } header: {
                Text("Launch")
            } footer: {
                Text("JIT needs the steps on the JIT page in Settings. Apps that don't need JIT run fine without it.")
            }

            Section {
                PerchLocalInstallButton()
                Button("Open Perch", systemImage: "puzzlepiece.extension") {
                    KestrelBridge.shared.openKestrelApp(.perch, payload: nil, newWindow: false)
                }
            } header: {
                Text("Tweaks")
            } footer: {
                Text("Only install compatible tweaks you trust. Perch manages tweaks for apps inside Kestrel. It cannot jailbreak or modify iPadOS.")
            }

            Section {
                Button {
                    exportData()
                } label: {
                    if exporting {
                        HStack { Text("Exporting…"); Spacer(); ProgressView() }
                    } else {
                        Label("Export Data to Files", systemImage: "square.and.arrow.up")
                    }
                }
                .disabled(exporting || dataFolder == nil)
                Button(role: .destructive) {
                    confirmClear = true
                } label: {
                    Label("Clear Data", systemImage: "trash")
                }
                .disabled(dataFolder == nil)
            } header: {
                Text("Data")
            } footer: {
                Text("Export saves a .zip of this app's data in Files > Exports. Clear Data signs you out of the app and removes its saved files and settings.")
            }
        }
        .navigationTitle(app.displayName)
        .kPage()
        .alert("New Bundle ID", isPresented: $editingID) {
            TextField("com.example.app", text: $newID)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Cancel", role: .cancel) {}
            Button("Change") { changeID(to: newID) }
        } message: {
            Text("The app signs itself again the next time you open it.")
        }
        .alert("Clear this app's data?", isPresented: $confirmClear) {
            Button("Cancel", role: .cancel) {}
            Button("Clear Data", role: .destructive) { clearData() }
        } message: {
            Text("This can't be undone. Export it first if you want a copy.")
        }
        .alert(idMessage ?? dataMessage ?? "", isPresented: Binding(
            get: { idMessage != nil || dataMessage != nil },
            set: { if !$0 { idMessage = nil; dataMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        }
    }

    private var dataFolder: URL? {
        (app.uiSelectedContainer ?? app.uiContainers.first)?.containerURL
    }

    private func changeID(to value: String) {
        let next = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let before = app.bundleIdentifier
        guard next != before else { return }
        guard !app.isAppRunning, !app.isSigningInProgress else { idMessage = "Close the app and wait for signing to finish."; return }
        guard KV2Rules.validBundleID(next), !KV2Rules.isHost(next, signedID: Bundle.main.bundleIdentifier) else {
            idMessage = "Choose a unique bundle ID like com.example.reader."
            return
        }
        let shared = DataManager.shared.model
        let restoring = next == app.appInfo.kestrelOriginalBundleIdentifier()
        if !restoring && (shared.apps + shared.hiddenApps).contains(where: {
            $0 !== app && $0.bundleIdentifier.caseInsensitiveCompare(next) == .orderedSame
        }) { idMessage = "That identifier is unavailable. Pick another one."; return }
        let originalKey = app.homeKey
        var problem: NSString?
        if app.appInfo.kestrelSetBundleIdentifier(next, error: &problem) {
            let revision = UserDefaults.standard.integer(forKey: KStudio.revisionKey)
            if let png = KStudio.iconImage(for: before, revision: revision)?.pngData(),
               KStudio.iconImage(for: next, revision: revision) == nil { _ = KStudio.setIcon(png, for: next) }
            if let originalKey, let newKey = app.homeKey {
                NotificationCenter.default.post(name: .kestrelGuestIdentityChanged, object: nil,
                                                userInfo: ["was": originalKey, "now": newKey])
            }
            app.objectWillChange.send()
            idMessage = "Bundle ID changed. Open the app to sign it again."
        } else {
            idMessage = (problem as String?) ?? "Could not change the bundle ID."
        }
    }

    private func clearData() {
        guard let folder = dataFolder else { return }
        let fm = FileManager.default
        var failed = 0
        for name in ["Documents", "Library", "tmp", "SystemData"] {
            let sub = folder.appendingPathComponent(name)
            guard let items = try? fm.contentsOfDirectory(at: sub, includingPropertiesForKeys: nil) else { continue }
            for item in items {
                do { try fm.removeItem(at: item) } catch { failed += 1 }
            }
        }
        dataMessage = failed == 0 ? "Data cleared." : "Data cleared, but \(failed) items couldn't be removed."
    }

    private func exportData() {
        guard let folder = dataFolder else { return }
        exporting = true
        let name: String = app.appInfo.displayName() ?? "App"
        Task.detached {
            let result = KDataExport.zip(folder, named: name)
            await MainActor.run {
                exporting = false
                dataMessage = result
            }
        }
    }
}

enum KDataExport {
    /// Zips a folder into Documents/Kestrel/Files/Exports and returns a message.
    static func zip(_ folder: URL, named name: String) -> String {
        let exports = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Kestrel/Files/Exports", isDirectory: true)
        try? FileManager.default.createDirectory(at: exports, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let safe = name.replacingOccurrences(of: "/", with: "-")
        let target = exports.appendingPathComponent("\(safe) data \(stamp).zip")
        var coordError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &coordError) { zipped in
            do {
                try FileManager.default.copyItem(at: zipped, to: target)
            } catch {
                copyError = error
            }
        }
        if let err = coordError ?? copyError {
            return "Export failed: \(err.localizedDescription)"
        }
        return "Saved \(target.lastPathComponent) in Files > Exports."
    }
}

// MARK: - JIT

/// Kestrel's page for the built-in JIT (StikJIT, MPL-2.0), which reaches the
/// device through the LocalDevVPN loopback with a pairing file.
@available(iOS 26.0, *)
struct KJITPage: View {
    @ObservedObject private var status = ZCJITStatus.shared
    @AppStorage("LCJITEnablerType", store: LCUtils.appGroupUserDefault) private var enabler: JITEnablerType = .off
    @State private var available = ZCJITModule.isAvailable
    @State private var pairing = ZCJITModule.pairingSummary
    @State private var ddi = ZCJITModule.ddiCacheSummary
    @State private var importing = false
    @State private var message: String?
    @State private var downloading = false
    @State private var progress: String?

    private var builtInOn: Bool { enabler == .BuiltIn && available && ZCJITModule.hasHelper }
    private var pairingFound: Bool { pairing.hasPrefix("Found") }
    private var ddiReady: Bool { ddi.hasPrefix("Downloaded") }

    var body: some View {
        Section {
            Toggle("Built-in JIT", isOn: Binding(get: { builtInOn }, set: { on in
                if on {
                    if !ZCJITModule.isAvailable { _ = ZCJITModule.restore() }
                    if ZCJITModule.isDisabled { _ = ZCJITModule.setEnabled(true) }
                    available = ZCJITModule.isAvailable
                    if available {
                        enabler = .BuiltIn
                    } else {
                        message = "Built-in JIT couldn't turn on. Step that failed: installing the JIT module. " + (ZCJITModule.lastError ?? "The module file wasn't found after restoring it.")
                    }
                } else {
                    enabler = .off
                }
            }))
            .disabled(!ZCJITModule.hasHelper)
            LabeledContent("LiveProcess", value: ZCJITModule.hasHelper ? "Included" : "Missing")
            if !ZCJITModule.hasHelper {
                Label(ZCJITModule.helperHint, systemImage: "info.circle").foregroundStyle(.secondary)
            }
            LabeledContent("Status", value: statusText)
            if let line = status.lastProgressLine, !line.isEmpty {
                Text(line).font(.caption).foregroundStyle(.secondary)
            }
        } header: {
            Text("JIT")
        } footer: {
            Text("With built-in JIT enabled, Kestrel requests JIT when you open a compatible app with Launch with JIT turned on. Pairing alone does not enable JIT.")
        }

        Section {
            step(1, "Turn on Developer Mode", "Settings app on your iPad > Privacy & Security > Developer Mode, then restart.", done: nil)
            step(2, "Get a pairing file", "Import the Remote Pairing file created for this iPad on your computer. Kestrel also checks the signer for an existing pairing. Keep this file private.", done: pairingFound)
            Button { importing = true } label: { Label("Import Pairing File", systemImage: "doc.badge.plus") }
            step(3, "Connect LocalDevVPN", "Get LocalDevVPN from the App Store, open it and tap Connect. Leave it on while you use JIT.", done: nil)
            step(4, "Download developer files", "About 17 MB, once.", done: ddiReady)
            Button {
                downloadDDI()
            } label: {
                if downloading {
                    HStack { Text(progress ?? "Downloading…"); Spacer(); ProgressView() }
                } else {
                    Label(ddiReady ? "Downloaded" : "Download Now", systemImage: "arrow.down.circle")
                }
            }
            .disabled(downloading || ddiReady)
            step(5, "Turn on JIT for an app", "Settings > App Manager > pick the app > Launch with JIT, then open it.", done: nil)
        } header: {
            Text("Set Up")
        }

        Section {
            LabeledContent("Pairing file", value: pairingFound ? "Found" : "Not found")
            LabeledContent("Developer files", value: ddiReady ? "Downloaded" : "Not yet")
            NavigationLink("Advanced JIT Settings") { JITSettingsView() }
        } footer: {
            Text("On iPadOS 26 with newer chips (like M5), JIT only works for apps that support iOS 26's script-based JIT, and some iPadOS updates (26.4 and later) may break it until StikJIT is updated. Built-in JIT uses StikJIT (MPL-2.0). See Credits.")
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data, .propertyList, .item]) { result in
            switch result {
            case .success(let url):
                let warning = ZCJITModule.importPairingFile(from: url)
                message = warning ?? "Pairing file imported."
                refresh()
            case .failure(let error):
                message = "Import failed: \(error.localizedDescription)"
            }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .onAppear {
            if enabler == .BuiltIn && !ZCJITModule.hasHelper { enabler = .off }
            refresh()
            if ZCJITModule.hasHelper { ZCJITModule.warmUpForUse() }
        }
    }

    private var statusText: String {
        switch status.state {
        case .idle:
            guard builtInOn else { return "Off" }
            if !pairingFound { return "Pairing needed" }
            if !ddiReady { return "Developer files needed" }
            return "Configured"
        case .downloadingDDI: return "Downloading developer files"
        case .attaching: return "Turning on JIT…"
        case .attached: return "JIT is on"
        case .failed(let reason, _): return "Didn't work: \(reason)"
        }
    }

    private func step(_ number: Int, _ title: String, _ detail: String, done: Bool?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: done == true ? "checkmark.circle.fill" : "\(number).circle")
                .foregroundStyle(done == true ? Color.green : Color.accentColor)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func refresh() {
        available = ZCJITModule.isAvailable
        pairing = ZCJITModule.pairingSummary
        ddi = ZCJITModule.ddiCacheSummary
    }

    private func downloadDDI() {
        downloading = true
        Task {
            await ZCJITModule.ensureDDIDownloaded { line in
                Task { @MainActor in progress = line }
            }
            downloading = false
            refresh()
            if !ddiReady { message = "The download didn't finish. Check your internet connection and try again." }
        }
    }
}

// MARK: - Sound

/// Sound in Kestrel OS and in apps it runs. The ambient sound categories go
/// quiet in Silent Mode, so by default Kestrel plays them as Playback.
enum KAudio {
    static let key = "KestrelAudioIgnoresSilent"

    static var ignoresSilentMode: Bool {
        get { (LCUtils.appGroupUserDefault.object(forKey: key) as? Bool) ?? true }
        set {
            LCUtils.appGroupUserDefault.set(newValue, forKey: key)
            configure()
        }
    }

    /// Sets Kestrel's own sound session so web pages, videos and Kestrel apps
    /// can be heard.
    static func configure() {
        let session = AVAudioSession.sharedInstance()
        if ignoresSilentMode {
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        } else {
            try? session.setCategory(.ambient)
        }
        try? session.setActive(true)
    }
}

@available(iOS 26.0, *)
struct KSoundSection: View {
    @State private var ignoresSilent = KAudio.ignoresSilentMode

    var body: some View {
        Section {
            Toggle("Play Sound in Silent Mode", isOn: Binding(get: { ignoresSilent }, set: { on in
                ignoresSilent = on
                KAudio.ignoresSilentMode = on
            }))
        } header: {
            Text("Sound")
        } footer: {
            Text("Many apps and games go quiet when your iPad is in Silent Mode. With this on, Kestrel OS and the apps it runs play sound anyway. Reopen an app after changing this. If you still hear nothing, check the volume buttons and that Silent Mode is off in your iPad's Control Center.")
        }
    }
}
