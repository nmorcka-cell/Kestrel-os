import SwiftUI

/// Settings > Colors: every color in Kestrel OS, with a live preview.
@available(iOS 26.0, *)
struct KColorsPage: View {
    @ObservedObject private var store = KPaletteStore.shared
    @AppStorage(SettingsKey.accent) private var accent = 0
    @State private var isNaming = false
    @State private var name = ""
    @State private var isImporting = false
    @State private var code = ""
    @State private var problem: String?

    private var palette: KPalette { store.palette }

    var body: some View {
        Group {
            Section { KColorsPreview(palette: palette).listRowInsets(EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14)) }
            accentSection
            palettes
            appColors
            backdrop
            windows
            details
            sharing
        }
    }

    // MARK: Pickers

    /// A picker for a color that is always set.
    private func picker(_ title: String, _ path: WritableKeyPath<KPalette, KRGB>) -> some View {
        ColorPicker(title, selection: Binding(get: { palette[keyPath: path].color }, set: { new in store.edit { $0[keyPath: path] = KRGB(new) } }), supportsOpacity: false)
    }

    /// A switch for Kestrel's usual color, and a picker when it's off.
    @ViewBuilder private func optional(_ title: String, _ path: WritableKeyPath<KPalette, KRGB?>, start: KRGB) -> some View {
        Toggle(title, isOn: Binding(get: { palette[keyPath: path] != nil }, set: { isOn in
            withAnimation(.snappy) { store.edit { $0[keyPath: path] = isOn ? start : nil } }
        }))
        if let color = palette[keyPath: path] {
            ColorPicker("Color", selection: Binding(get: { color.color }, set: { new in store.edit { $0[keyPath: path] = KRGB(new) } }), supportsOpacity: false)
        }
    }

    private var accentSection: some View {
        Section {
            KAccentRow()
            ColorPicker("Any Color", selection: Binding(get: { palette.accent.color }, set: { store.setAccent(KRGB($0)) }), supportsOpacity: false)
            DisclosureGroup("Goes Well With It") {
                ForEach(palette.accent.companions, id: \.name) { item in
                    Button { withAnimation(.snappy) { store.edit { $0.second = item.color } } } label: {
                        HStack {
                            Circle().fill(item.color.color.gradient).frame(width: 28, height: 28)
                            Text(item.name)
                            Spacer()
                            if palette.second == item.color { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            Text("Accent")
        } footer: {
            Text("Buttons, switches and highlights use it. Tap a color that goes well with it to make it the second color of backdrops.")
        }
    }

    private var palettes: some View {
        Section {
            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(KPalette.presets) { swatch($0) }
                    ForEach(store.saved) { item in
                        swatch(item).contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) { withAnimation { store.delete(item) } }
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
            Button("Surprise Me", systemImage: "dice") {
                var generator = SystemRandomNumberGenerator()
                store.use(.random(using: &generator))
            }
            Button("Match My Wallpaper", systemImage: "photo") { store.matchWallpaper() }
            Button("Save These Colors", systemImage: "square.and.arrow.down") { isNaming = true }
                .alert("Name These Colors", isPresented: $isNaming) {
                    TextField("My Colors", text: $name)
                    Button("Save") {
                        store.save(named: name)
                        name = ""
                    }
                    Button("Cancel", role: .cancel) { name = "" }
                }
            if store.previous != nil { Button("Undo", systemImage: "arrow.uturn.backward") { store.undo() } }
        } header: {
            Text("Palettes")
        } footer: {
            Text("Press and hold one you saved to delete it.")
        }
    }

    private func swatch(_ item: KPalette) -> some View {
        Button { store.use(item) } label: {
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LinearGradient(colors: [item.accent.color, (item.second ?? KPalette.partner(of: item.accent)).color], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 72, height: 72)
                    .overlay {
                        if palette.id == item.id { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.white) }
                    }
                Text(item.name).font(.caption).lineLimit(1).frame(width: 76)
            }
        }
        .buttonStyle(KCardPress())
        .accessibilityAddTraits(palette.id == item.id ? .isSelected : [])
    }

    private var appColors: some View {
        Section {
            Picker("Color of Apps", selection: Binding(get: { palette.mode }, set: { new in withAnimation(.smooth) { store.edit { $0.mode = new } } })) {
                ForEach(KPalette.Mode.allCases) { Text($0.name).tag($0) }
            }
            NavigationLink("Pick a Color for One App") { KAppColorsPage().kPage() }
        } header: {
            Text("Apps")
        }
    }

    private var backdrop: some View {
        Section {
            Picker("Style", selection: Binding(get: { palette.backdrop }, set: { new in withAnimation(.smooth) { store.edit { $0.backdrop = new } } })) {
                ForEach(KPalette.Backdrop.allCases) { Text($0.name).tag($0) }
            }
            if palette.backdrop != .off {
                LabeledContent("Amount of Color") {
                    Slider(value: Binding(get: { palette.strength }, set: { new in store.edit { $0.strength = new } }), in: 0.2...2).frame(maxWidth: 260)
                }
                optional("Second Color of My Own", \.second, start: KPalette.partner(of: palette.accent))
            }
        } header: {
            Text("App Backdrops")
        } footer: {
            Text("The second color shows with One Color Everywhere.")
        }
    }

    private var windows: some View {
        Section("Windows") {
            Picker("Window Buttons", selection: Binding(get: { palette.buttons }, set: { new in withAnimation(.snappy) { store.edit { $0.buttons = new } } })) {
                ForEach(KPalette.Buttons.allCases) { Text($0.name).tag($0) }
            }
            if palette.buttons == .custom {
                picker("Close", \.closeButton)
                picker("Minimize", \.smallButton)
                picker("Full Screen", \.fullButton)
            }
            optional("Colored Window Edge", \.windowEdge, start: palette.accent)
        }
    }

    private var details: some View {
        Section("Cards, Island and Status Bar") {
            LabeledContent("Color in Cards") {
                Slider(value: Binding(get: { palette.cardTint }, set: { new in store.edit { $0.cardTint = new } }), in: 0...1).frame(maxWidth: 260)
            }
            LabeledContent("Solid Cards") {
                Slider(value: Binding(get: { palette.cardOpacity }, set: { new in store.edit { $0.cardOpacity = new } }), in: 0.2...1.25).frame(maxWidth: 260)
            }
            optional("Colored Island Edge", \.islandEdge, start: palette.accent)
            optional("Colored Status Bar", \.statusBar, start: palette.accent.readable(onDark: true))
        }
    }

    private var sharing: some View {
        Section {
            ShareLink(item: palette.shareCode) { Label("Share These Colors", systemImage: "square.and.arrow.up") }
            Button("Paste a Color Code", systemImage: "doc.on.clipboard") { isImporting = true }
                .alert("Paste a Color Code", isPresented: $isImporting) {
                    TextField("KESTREL1-…", text: $code)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Use") {
                        if let shared = KPalette(shareCode: code) { store.use(shared) } else { problem = "That isn't a Kestrel color code. Copy all of it and try again." }
                        code = ""
                    }
                    Button("Cancel", role: .cancel) { code = "" }
                }
                .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                    Button("OK", role: .cancel) {}
                }
            Button("Back to Kestrel's Colors", role: .destructive) {
                store.use(KPalette.presets[0])
                accent = 0
            }
        } header: {
            Text("Share")
        } footer: {
            Text("A color code is only text. Send it to someone with Kestrel OS and they can paste it here.")
        }
    }
}

/// The six ready-made accents, and your own when it's in use.
@available(iOS 26.0, *)
struct KAccentRow: View {
    @ObservedObject private var store = KPaletteStore.shared
    @AppStorage(SettingsKey.accent) private var accent = 0

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(Theme.accents.indices, id: \.self) { index in
                    dot(Theme.accents[index].color, Theme.accents[index].name, isPicked: accent == index) { store.pickAccent(index) }
                }
                if accent == KPaletteStore.customAccent {
                    dot(store.palette.accent.color, "My own color", isPicked: true) {}
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func dot(_ color: Color, _ name: String, isPicked: Bool, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Circle().fill(color.gradient)
                .frame(width: 28, height: 28)
                .padding(4)
                .overlay { Circle().strokeBorder(color, lineWidth: 2).opacity(isPicked ? 1 : 0) }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(name)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

/// A small window drawn with the palette, light and dark.
@available(iOS 26.0, *)
private struct KColorsPreview: View {
    let palette: KPalette

    var body: some View {
        HStack(spacing: 12) {
            window.environment(\.colorScheme, .light)
            window.environment(\.colorScheme, .dark)
        }
        .frame(height: 170)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of your colors in light and dark")
    }

    private var window: some View { KColorsPreviewWindow(palette: palette) }
}

@available(iOS 26.0, *)
private struct KColorsPreviewWindow: View {
    let palette: KPalette
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 5) {
                ForEach(0..<3) { index in Circle().fill(palette.windowButton(index)).frame(width: 9, height: 9) }
            }
            VStack(alignment: .leading, spacing: 6) {
                Capsule().fill(.primary.opacity(0.7)).frame(width: 70, height: 7)
                Capsule().fill(.primary.opacity(0.3)).frame(width: 100, height: 6)
            }
            .kCard(radius: 12, padding: 12)
            Text("Button")
                .font(.caption.bold())
                .foregroundStyle(palette.accent.contrast(with: .white) > 2 ? .white : .black)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(palette.accent.color, in: .capsule)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { KBackdropArt(app: .settings) }
        .clipShape(shape)
        .overlay { shape.strokeBorder(palette.windowEdge?.color ?? .primary.opacity(0.12), lineWidth: palette.windowEdge == nil ? 0.5 : 2) }
    }
}

/// Pick a color for any single app.
@available(iOS 26.0, *)
struct KAppColorsPage: View {
    @ObservedObject private var store = KPaletteStore.shared

    var body: some View {
        List {
            Section {
                ForEach(AppID.allCases.filter { $0 != .apps && $0 != .library }) { app in
                    HStack(spacing: 14) {
                        AppIcon(app: app, size: 34)
                        ColorPicker(app.name, selection: Binding(get: { store.palette.colors(for: app).0 }, set: { new in store.edit { $0.apps[app.rawValue] = KRGB(new) } }), supportsOpacity: false)
                        if store.palette.apps[app.rawValue] != nil {
                            Button("Use the usual color", systemImage: "arrow.counterclockwise") {
                                withAnimation(.snappy) { store.edit { $0.apps[app.rawValue] = nil } }
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                        }
                    }
                }
            } footer: {
                Text("Colors the app's backdrop and buttons. Its icon stays as it is.")
            }
            if !store.palette.apps.isEmpty {
                Section { Button("Reset All Apps", role: .destructive) { withAnimation { store.edit { $0.apps = [:] } } } }
            }
        }
        .navigationTitle("App Colors")
        .navigationBarTitleDisplayMode(.inline)
    }
}
