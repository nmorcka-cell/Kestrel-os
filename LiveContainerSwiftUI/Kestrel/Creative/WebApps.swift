// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension KWebPin {
    static let revisionKey = "kestrel.webPins.revision"
    static let symbols = ["globe", "bolt.fill", "gamecontroller.fill", "star.fill", "book.fill",
                          "sparkles", "paintbrush.fill", "hammer.fill", "headphones", "play.fill",
                          "cloud.fill", "paperplane.fill", "graduationcap.fill", "puzzlepiece.fill", "heart.fill"]
    @MainActor
    static func save(_ pins: [Self]) throws {
        let data = try JSONEncoder().encode(pins)
        let defaults = UserDefaults.standard
        defaults.set(data, forKey: key)
        defaults.set(defaults.integer(forKey: revisionKey) &+ 1, forKey: revisionKey)
        NotificationCenter.default.post(name: changed, object: nil)
    }
}

@available(iOS 26.0, *)
struct WebAppTile: View {
    let pin: KWebPin
    let size: CGFloat
    @AppStorage(KStudio.revisionKey) private var revision = 0
    @AppStorage(KStudio.shapeKey) private var shapeIndex = 0

    var body: some View {
        Group {
            if let image = KStudio.iconImage(for: pin.homeID, revision: revision) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                IconArtwork(pair: InkPair(rawValue: pin.ink) ?? .sky, glyph: pin.symbol,
                            initials: "", fraction: 0.53, shine: true, size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(KIconShape(choice: shapeIndex))
    }
}

@available(iOS 26.0, *)
struct KWebAppsView: View {
    @Environment(\.kPayload) private var payload
    @State private var pins = KWebPin.all()
    @State private var editing: KWebPin?
    @State private var removing: KWebPin?
    @State private var query = ""
    @State private var problem: String?
    @State private var handled = false

    private func add() {
        guard pins.count < KWebPin.limit else {
            problem = "Remove a web app before adding another."
            return
        }
        editing = KWebPin(id: UUID(), title: "", address: "", symbol: "globe", ink: "Sky")
    }

    private func update(_ pin: KWebPin) {
        do {
            var items = KWebPin.all()
            if let i = items.firstIndex(where: { $0.id == pin.id }) {
                items[i] = pin
            } else {
                guard items.count < KWebPin.limit else { problem = "No space for another web app."; return }
                items.append(pin)
            }
            KestrelHomeApps.hidden.remove(pin.homeID)
            try KWebPin.save(items)
            pins = items
        } catch { problem = error.localizedDescription }
    }

    private func delete(_ pin: KWebPin) {
        do {
            let items = KWebPin.all().filter { $0.id != pin.id }
            try KWebPin.save(items)
            KestrelHomeApps.hidden.remove(pin.homeID)
            KStudio.removeIcon(for: pin.homeID)
            pins = items
        } catch { problem = error.localizedDescription }
    }

    private var results: [KWebPin] {
        pins.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) ||
            $0.address.localizedCaseInsensitiveContains(query) }
    }

    private func row(_ pin: KWebPin) -> some View {
        HStack(spacing: 14) {
            Button { KestrelHomeApps.open(pin.homeID, newWindow: true) } label: {
                HStack(spacing: 12) {
                    WebAppTile(pin: pin, size: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(pin.title).font(.headline).lineLimit(1)
                        Text(URL(string: pin.address)?.host ?? pin.address)
                            .foregroundStyle(.secondary).font(.subheadline).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Menu {
                Button("Edit", systemImage: "pencil") { editing = pin }
                if KestrelHomeApps.hidden.contains(pin.homeID) {
                    Button("Add to Home Screen", systemImage: "plus.app") { update(pin) }
                }
                Button("Delete", systemImage: "trash", role: .destructive) { removing = pin }
            } label: { Image(systemName: "ellipsis.circle").font(.title2).frame(width: 44, height: 44) }
            .accessibilityLabel("Options for \(pin.title)")
        }
        .kCard(radius: 19, padding: 12)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if pins.isEmpty {
                    ContentUnavailableView {
                        Label("Your web apps", systemImage: "square.stack.3d.up.fill")
                    } description: {
                        Text("Give a website its own icon on the Kestrel Home Screen. It opens in Glide.")
                    } actions: {
                        Button("Add Web App", action: add).buttonStyle(.borderedProminent)
                    }.padding(.top, 35)
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 285), spacing: 12)], spacing: 12) {
                        ForEach(results) { pin in row(pin) }
                    }.padding(16)
                }
            }
            .navigationTitle("Web Apps")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Name or website")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Web App", systemImage: "plus", action: add)
                }
            }
            .sheet(item: $editing) { pin in
                KWebAppEditor(pin: pin, exists: pins.contains { $0.id == pin.id }, commit: update)
            }
            .onAppear {
                pins = KWebPin.all()
                if !handled {
                    handled = true
                    if payload == "new" { add() }
                    else if let payload { editing = KWebPin.get(payload) }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: KWebPin.changed)) { _ in pins = KWebPin.all() }
            .alert(item: $removing) { pin in
                Alert(title: Text("Delete \(pin.title)?"),
                      message: Text("This removes its web shortcut and icon from Kestrel."),
                      primaryButton: .destructive(Text("Delete")) { delete(pin) }, secondaryButton: .cancel())
            }
            .alert("Web Apps", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK") { problem = nil }
            } message: { Text(problem ?? "") }
        }
    }
}

@available(iOS 26.0, *)
private struct KWebAppEditor: View {
    @State var pin: KWebPin
    let exists: Bool
    let commit: (KWebPin) -> Void
    @Environment(\.dismiss) private var dismiss
    private var normalized: String? { KWebPin.normalize(pin.address) }
    private var name: String { pin.title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 10) {
                        WebAppTile(pin: pin, size: 82).shadow(color: .black.opacity(0.13), radius: 7, y: 4)
                        Text(name.isEmpty ? "Web App" : name).font(.headline).lineLimit(1)
                    }.frame(maxWidth: .infinity).padding(.vertical, 12)
                    TextField("Name", text: $pin.title)
                        .onChange(of: pin.title) { _, value in if value.count > 32 { pin.title = String(value.prefix(32)) } }
                    TextField("example.org", text: $pin.address)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                } footer: {
                    Text(normalized == nil && !pin.address.isEmpty ? "Enter a valid HTTPS website." :
                            "Opens in Glide. Saved only inside Kestrel.")
                }
                Section("Color") {
                    HStack(spacing: 6) {
                        ForEach(InkPair.allCases) { ink in
                            Button { pin.ink = ink.rawValue } label: {
                                Circle().fill(ink.paint).frame(maxWidth: .infinity, minHeight: 32, maxHeight: 40)
                                    .overlay { if pin.ink == ink.rawValue { Image(systemName: "checkmark").bold().foregroundStyle(.white) } }
                            }.buttonStyle(.plain).accessibilityLabel(ink.rawValue)
                        }
                    }
                }
                Section("Symbol") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 43))]) {
                        ForEach(KWebPin.symbols, id: \.self) { symbol in
                            Button { pin.symbol = symbol } label: {
                                Image(systemName: symbol).font(.title3)
                                    .frame(width: 43, height: 43)
                                    .background(pin.symbol == symbol ? Color.accentColor.opacity(0.22) : .clear,
                                                in: RoundedRectangle(cornerRadius: 12))
                            }.buttonStyle(.plain)
                        }
                    }
                    if KStudio.iconImage(for: pin.homeID, revision: UserDefaults.standard.integer(forKey: KStudio.revisionKey)) != nil {
                        Text("A custom icon is active. Reset it in Icon Lab to see color and symbol changes.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(exists ? "Edit Web App" : "New Web App")
            .navigationBarTitleDisplayMode(.inline)
            .scrollContentBackground(.visible)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(exists ? "Save" : "Add") {
                        guard let normalized, !name.isEmpty else { return }
                        var item = pin
                        item.address = normalized
                        item.title = name
                        commit(item)
                        dismiss()
                    }.disabled(name.isEmpty || normalized == nil)
                }
            }
        }
    }
}
