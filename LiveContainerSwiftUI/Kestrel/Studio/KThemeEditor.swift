import SwiftUI

/// Makes or changes a theme, with the preview following every change.
@available(iOS 26.0, *)
struct KThemeEditor: View {
    @State var theme: KTheme
    let onSave: (KTheme) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.self) private var environment
    @State private var first: Color
    @State private var second: Color
    @State private var glow: Color
    @State private var showsLockScreen = false

    init(theme: KTheme, onSave: @escaping (KTheme) -> Void) {
        _theme = State(initialValue: theme)
        _first = State(initialValue: KTheme.color(theme.first))
        _second = State(initialValue: KTheme.color(theme.second))
        _glow = State(initialValue: KTheme.color(theme.glow))
        self.onSave = onSave
    }

    private var keepsWallpaper: Bool { theme.wallpaperIndex != nil }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                KThemePreview(theme: theme, showsLockScreen: showsLockScreen)
                    .frame(maxHeight: 260)
                    .clipShape(.rect(cornerRadius: 28))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                Form {
                    Section {
                        TextField("Name", text: $theme.name)
                        Toggle("Show the Lock Screen", isOn: $showsLockScreen.animation(.smooth))
                    }
                    if !keepsWallpaper {
                        Section("Wallpaper") {
                            Picker("Style", selection: $theme.wallStyle) {
                                ForEach(WallStyle.allCases, id: \.self) { Text($0.name).tag($0.rawValue) }
                            }
                            ColorPicker("First Color", selection: $first, supportsOpacity: false)
                            ColorPicker("Second Color", selection: $second, supportsOpacity: false)
                            ColorPicker("Highlight", selection: $glow, supportsOpacity: false)
                            Button("Shuffle Colors", systemImage: "shuffle", action: shuffle)
                        }
                    }
                    Section("Motion") {
                        Toggle("Animated", isOn: $theme.isAnimated)
                        if theme.isAnimated {
                            LabeledContent("Speed") { Slider(value: $theme.speed, in: 0.3...2) }
                        }
                    }
                    Section("Look") {
                        Picker("Accent", selection: $theme.accent) {
                            ForEach(Theme.accents.indices, id: \.self) { Text(Theme.accents[$0].name).tag($0) }
                            Text("My Own Color").tag(KPaletteStore.customAccent)
                        }
                        Picker("Appearance", selection: $theme.appearance) {
                            Text("Automatic").tag(0)
                            Text("Light").tag(1)
                            Text("Dark").tag(2)
                        }
                        Picker("Glass", selection: $theme.glassLook) {
                            ForEach(GlassLook.allCases) { Text($0.name).tag($0.rawValue) }
                        }
                        Picker("Icon Style", selection: $theme.iconStyle) {
                            ForEach(IconStyle.allCases) { Text($0.name).tag($0.rawValue) }
                        }
                        Picker("Icon Shape", selection: $theme.iconShape) {
                            ForEach(KIconShape.names.indices, id: \.self) { Text(KIconShape.names[$0]).tag($0) }
                        }
                        Picker("Clock Font", selection: $theme.lockFont) {
                            ForEach(KLockFont.allCases) { Text($0.name).tag($0.rawValue) }
                        }
                    }
                }
            }
            .navigationTitle("Theme")
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if theme.name.trimmingCharacters(in: .whitespaces).isEmpty { theme.name = "My Theme" }
                        onSave(theme)
                        dismiss()
                    }
                }
            }
            .onChange(of: first) { _, color in theme.first = parts(color) }
            .onChange(of: second) { _, color in theme.second = parts(color) }
            .onChange(of: glow) { _, color in theme.glow = parts(color) }
        }
        .presentationDetents([.large])
    }

    private func parts(_ color: Color) -> [Double] {
        let c = color.resolve(in: environment)
        return [Double(c.red), Double(c.green), Double(c.blue)].map { min(1, max(0, $0)) }
    }

    /// Colors that go together: neighbors on the wheel and a light highlight.
    private func shuffle() {
        let hue = Double.random(in: 0...1)
        let step = Double.random(in: 0.08...0.2) * (Bool.random() ? 1 : -1)
        func wrap(_ value: Double) -> Double { value - value.rounded(.down) }
        withAnimation(.smooth) {
            first = Color(hue: hue, saturation: 0.8, brightness: 0.4)
            second = Color(hue: wrap(hue + step), saturation: 0.65, brightness: 0.85)
            glow = Color(hue: wrap(hue + step * 2), saturation: 0.35, brightness: 1)
        }
    }
}
