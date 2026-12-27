//
//  KKeysApp.swift
//  Kestrel OS
//
//  Keyring: sign-in codes (2FA) and passwords, behind Face ID or the
//  Kestrel passcode.
//
import PhotosUI
import SwiftUI
import Vision
import VisionKit

@available(iOS 26.0, *)
struct KKeysApp: View {
    @ObservedObject private var store = KKeyStore.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var search = ""
    @State private var editing: KKey?
    @State private var scanning = false
    @State private var photo: PhotosPickerItem?
    @State private var problem: String?
    @State private var copied: UUID?

    private var shown: [KKey] {
        search.isEmpty ? store.keys : store.keys.filter { "\($0.name) \($0.user) \($0.site)".localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        Group {
            if store.isOpen { list } else { KKeysGate() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { editing = nil; store.close() }
        }
        .onDisappear { store.close() }
    }

    private var list: some View {
        NavigationStack {
            List {
                let codes = shown.filter { $0.code != nil }
                if !codes.isEmpty {
                    Section("Sign-in Codes") {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            VStack(spacing: 0) {
                                ForEach(codes) { key in
                                    codeRow(key, at: context.date)
                                    if key.id != codes.last?.id { Divider() }
                                }
                            }
                        }
                    }
                }
                let passwords = shown.filter { !$0.password.isEmpty || $0.code == nil }
                if !passwords.isEmpty {
                    Section("Passwords") {
                        ForEach(passwords) { key in
                            Button { editing = key } label: {
                                HStack(spacing: 12) {
                                    badge(key)
                                    VStack(alignment: .leading) {
                                        Text(key.name).foregroundStyle(.primary)
                                        Text(key.user).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }
                            }
                            .swipeActions { Button("Copy") { copy(key.password, key.id) }.tint(.blue) }
                            .contextMenu {
                                Button("Copy Password", systemImage: "key") { copy(key.password, key.id) }
                                Button("Copy User Name", systemImage: "person") { copy(key.user, key.id) }
                            }
                        }
                    }
                }
                Section {} footer: {
                    Text("Kept in this iPad's Keychain only. They aren't in any backup, and they go if you erase the iPad, so keep each site's recovery codes somewhere else too. Copied passwords leave the clipboard after a minute.")
                }
            }
            .overlay {
                if store.keys.isEmpty {
                    ContentUnavailableView {
                        Label("Keyring", systemImage: "key.fill")
                    } description: {
                        Text("Keep the 6-digit codes that sites ask for when you sign in, and your passwords.")
                    } actions: {
                        Button("Add a Password or Code") { editing = KKey() }.buttonStyle(.glassProminent)
                    }
                }
            }
            .searchable(text: $search)
            .navigationTitle("Keyring")
            .kPage()
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Menu("Add", systemImage: "plus") {
                        if DataScannerViewController.isSupported { Button("Scan a QR Code", systemImage: "qrcode.viewfinder") { scanning = true } }
                        Button("Paste a Setup Link", systemImage: "doc.on.clipboard") { add(UIPasteboard.general.string ?? "") }
                        Button("Type It In", systemImage: "square.and.pencil") { editing = KKey() }
                    }
                    PhotosPicker(selection: $photo, matching: .images) { Label("QR Code From a Picture", systemImage: "photo") }
                    Button("Lock", systemImage: "lock") { store.close() }
                }
            }
            .sheet(item: $editing) { KKeyEditor(key: $0) }
            .sheet(isPresented: $scanning) {
                NavigationStack {
                    KDataScanner { text in
                        guard scanning, text.lowercased().hasPrefix("otpauth") else { return }
                        scanning = false
                        add(text)
                    }
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle("Scan a Sign-in QR Code")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { scanning = false } } }
                }
            }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                photo = nil
                Task {
                    guard let data = try? await item.loadTransferable(type: Data.self), let text = await Self.read(data) else {
                        problem = "No QR code was found in that picture."
                        return
                    }
                    add(text)
                }
            }
            .alert(problem ?? store.problem ?? "", isPresented: Binding(get: { problem != nil || store.problem != nil }, set: { if !$0 { problem = nil; store.problem = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func codeRow(_ key: KKey, at date: Date) -> some View {
        let code = key.code?.code(at: date) ?? "", left = key.code?.left(at: date) ?? 0, period = Double(key.code?.period ?? 30)
        let half = code.index(code.startIndex, offsetBy: code.count / 2)
        return HStack(spacing: 14) {
            badge(key)
            VStack(alignment: .leading, spacing: 2) {
                Text(key.user.isEmpty ? key.name : "\(key.name) · \(key.user)").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                Text(copied == key.id ? "Copied" : "\(String(code[..<half])) \(String(code[half...]))")
                    .font(.system(.title, design: .rounded, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(left <= 5 ? .red : .primary)
                    .contentTransition(.numericText())
            }
            Spacer()
            ZStack {
                Circle().stroke(.quaternary, lineWidth: 4)
                Circle().trim(from: 0, to: left / period).stroke(left <= 5 ? Color.red : .accentColor, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
                Text("\(Int(left.rounded(.up)))").font(.caption2.monospacedDigit())
            }
            .frame(width: 34, height: 34)
            .accessibilityLabel("\(Int(left)) seconds left")
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture { copy(code, key.id) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Copies the code")
        .contextMenu {
            Button("Copy Code", systemImage: "doc.on.doc") { copy(code, key.id) }
            Button("Edit", systemImage: "pencil") { editing = key }
        }
    }

    private func badge(_ key: KKey) -> some View {
        let hue = Double(key.name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 360 }) / 360
        return Text(String(key.name.first ?? "?").uppercased())
            .font(.headline).foregroundStyle(.white)
            .frame(width: 38, height: 38)
            .background(Color(hue: hue, saturation: 0.65, brightness: 0.75).gradient, in: .rect(cornerRadius: 11))
            .accessibilityHidden(true)
    }

    private func copy(_ text: String, _ id: UUID) {
        guard !text.isEmpty else { return }
        KKeyStore.copy(text)
        copied = id
        Task { try? await Task.sleep(nanoseconds: 1_200_000_000); if copied == id { copied = nil } }
    }

    private func add(_ link: String) {
        if let key = KKey(link: link) { editing = key } else {
            problem = link.lowercased().hasPrefix("otpauth-migration") ? "That code moves many accounts at once, which Keyring can't read. Export them one at a time." : "That isn't a sign-in setup code."
        }
    }

    private nonisolated static func read(_ data: Data) async -> String? {
        await Task.detached {
            let request = VNDetectBarcodesRequest()
            request.symbologies = [.qr]
            try? VNImageRequestHandler(data: data).perform([request])
            return request.results?.compactMap(\.payloadStringValue).first
        }.value
    }
}

/// Asks who is there before showing anything.
@available(iOS 26.0, *)
private struct KKeysGate: View {
    @ObservedObject private var store = KKeyStore.shared
    @State private var faceName = KPasscode.faceName
    @State private var askCode = false

    var body: some View {
        VStack(spacing: 18) {
            KSymbolTile(symbol: "key.fill", color: .orange, size: 76)
            Text("Keyring").font(.largeTitle.bold())
            if let faceName {
                Button("Open With \(faceName)", systemImage: faceName == "Face ID" ? "faceid" : "touchid") { Task { await face() } }
                    .buttonStyle(.glassProminent).controlSize(.large)
            }
            if KPasscode.isSet {
                Button("Use Kestrel Passcode") { askCode = true }
            } else if faceName == nil {
                Text("Set a passcode first in Settings > Lock Screen > Passcode & Doodle, or turn on Face ID or Touch ID on this iPad.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 380)
                Button("Open Settings") { OSState.shared.open(.settings, payload: "lock") }
            }
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { if faceName != nil { await face() } }
        .onAppear { faceName = KPasscode.faceName }
        .sheet(isPresented: $askCode) {
            ZStack {
                Color(red: 0.12, green: 0.10, blue: 0.24).ignoresSafeArea()
                KCodePad(kind: KPasscode.kind, style: KPadStyle(size: 0.9), title: "Enter your Kestrel passcode") { code in
                    guard KPasscode.check(code) else { return false }
                    askCode = false
                    open()
                    return true
                }
                .padding(24)
            }
            .environment(\.colorScheme, .dark)
        }
    }

    private func face() async { if await KPasscode.checkFace() { open() } }

    private func open() {
        store.load()
        withAnimation { store.isOpen = true }
    }
}

@available(iOS 26.0, *)
private struct KKeyEditor: View {
    @State var key: KKey
    @ObservedObject private var store = KKeyStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var secret = ""
    @State private var showsPassword = false
    @State private var length = 20.0
    @State private var hasDigits = true
    @State private var hasSigns = true
    @State private var confirmDelete = false
    @State private var problem: String?

    private var isNew: Bool { !store.keys.contains { $0.id == key.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, like Email", text: $key.name)
                    TextField("User name", text: $key.user).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Web address", text: $key.site).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section("Password") {
                    HStack {
                        Group {
                            if showsPassword { TextField("Password", text: $key.password).monospaced() } else { SecureField("Password", text: $key.password) }
                        }
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        Button(showsPassword ? "Hide" : "Show", systemImage: showsPassword ? "eye.slash" : "eye") { showsPassword.toggle() }
                        Button("Copy", systemImage: "doc.on.doc") { KKeyStore.copy(key.password) }.disabled(key.password.isEmpty)
                    }
                    .labelStyle(.iconOnly).buttonStyle(.borderless)
                    LabeledContent("Length: \(Int(length))") { Slider(value: $length, in: 8...48, step: 1) }
                    Toggle("Digits", isOn: $hasDigits)
                    Toggle("Signs", isOn: $hasSigns)
                    Button("Make a Password", systemImage: "wand.and.stars") {
                        key.password = KPasswordMint.password(length: Int(length), digits: hasDigits, signs: hasSigns)
                        showsPassword = true
                    }
                }
                Section {
                    TextField("Setup key from the site", text: $secret).textInputAutocapitalization(.characters).autocorrectionDisabled().monospaced()
                    if let code = key.code {
                        LabeledContent("Changes Every", value: "\(code.period) seconds")
                        if let link = key.link { Button("Copy Setup Link", systemImage: "link") { KKeyStore.copy(link) } }
                    }
                } header: { Text("Sign-in Codes") } footer: { Text("The letters a site shows when you turn on codes from an authenticator app. Leave it empty for a password only.") }
                Section("Notes") { TextField("Notes", text: $key.note, axis: .vertical).lineLimit(2...8) }
                if !isNew { Button("Delete", role: .destructive) { confirmDelete = true } }
            }
            .navigationTitle(isNew ? "New" : key.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(key.name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
            .confirmationDialog("Delete \(key.name)? This can't be undone.", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { store.delete(key); dismiss() }
            }
            .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) { Button("OK", role: .cancel) {} }
        }
        .onAppear { if let code = key.code { secret = KOneTimeCode.encode(code.secret) } }
        .interactiveDismissDisabled()
    }

    private func save() {
        if secret.trimmingCharacters(in: .whitespaces).isEmpty { key.code = nil } else {
            guard let data = KOneTimeCode.decode(secret) else { problem = "The setup key has letters it can't have. It uses A to Z and 2 to 7."; return }
            if key.code == nil { key.code = KOneTimeCode(secret: data) } else { key.code?.secret = data }
        }
        if store.save(key) { dismiss() } else { problem = store.problem; store.problem = nil }
    }
}
