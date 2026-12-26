import SwiftUI

/// Kestrel Studio 2.0's top part: a big live preview, the themes, and the
/// buttons to use, change and make one. Nothing changes until Use Theme.
@available(iOS 26.0, *)
struct KThemeGallery: View {
    @ObservedObject private var store = KThemeStore.shared
    @AppStorage(KTheme.activeKey) private var active = ""
    @AppStorage(KTheme.animatedKey) private var isAnimated = false
    @AppStorage(KTheme.speedKey) private var speed = 1.0
    @AppStorage(SettingsKey.wallpaper) private var wallpaper = 0
    @State private var selected = KTheme.presets[0]
    @State private var showsLockScreen = false
    @State private var editing: KTheme?
    @State private var applying = false

    private var all: [KTheme] { store.mine + KTheme.presets }

    var body: some View {
        Section {
            VStack(spacing: 14) {
                KThemePreview(theme: selected, showsLockScreen: showsLockScreen)
                    .frame(height: 300)
                    .clipShape(.rect(cornerRadius: 28))
                    .overlay { RoundedRectangle(cornerRadius: 28).strokeBorder(.white.opacity(0.18)) }
                    .id(selected.id)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                Picker("Preview", selection: $showsLockScreen.animation(.smooth)) {
                    Text("Home Screen").tag(false)
                    Text("Lock Screen").tag(true)
                }
                .pickerStyle(.segmented)
                HStack {
                    VStack(alignment: .leading) {
                        Text(selected.name).font(.title3.bold())
                        Text(active == selected.id ? "In use" : selected.isAnimated ? "Animated" : "Still")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if applying { ProgressView() }
                    Button("Use Theme", action: apply)
                        .buttonStyle(.glassProminent)
                        .disabled(applying)
                }
            }
            .padding(.vertical, 6)

            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(all) { card($0) }
                }
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)

            Button("Make a Theme", systemImage: "wand.and.stars") {
                var new = selected
                new.id = UUID().uuidString
                new.name = "My Theme"
                new.wallpaperIndex = nil
                editing = new
            }
            Button("Save the Look I Have Now", systemImage: "square.and.arrow.down") {
                let now = KTheme.current(named: "My Look \(store.mine.count + 1)")
                store.save(now)
                withAnimation(.smooth) { selected = now }
            }
            if store.previous != nil {
                Button("Undo Last Theme", systemImage: "arrow.uturn.backward") { Task { await store.undo() } }
            }
        } header: {
            Text("Themes")
        } footer: {
            Text("A theme sets the wallpaper, accent, icons, glass, light or dark look and lock screen clock together. Press and hold one of yours to change or delete it.")
        }

        Section {
            Toggle("Animated Wallpaper", isOn: $isAnimated)
            if isAnimated {
                LabeledContent("Speed") { Slider(value: $speed, in: 0.3...2) }
            }
            if wallpaper == -1 {
                Text("Photos don't animate. Pick a theme or a Kestrel wallpaper.").font(.footnote).foregroundStyle(.secondary)
            }
        } header: {
            Text("Motion")
        } footer: {
            Text("Plays on the Lock Screen and the Home Screen. It rests in Low Power Mode, with Reduce Motion on, and while an app covers it.")
        }
        .sheet(item: $editing) { theme in
            KThemeEditor(theme: theme) { saved in
                store.save(saved)
                withAnimation(.smooth) { selected = saved }
            }
        }
        .onAppear {
            if let now = all.first(where: { $0.id == active }) { selected = now }
        }
    }

    private func card(_ theme: KTheme) -> some View {
        Button {
            KDevice.tap()
            withAnimation(.smooth(duration: 0.35)) { selected = theme }
        } label: {
            VStack(spacing: 6) {
                KThemePreview(theme: theme, isLive: false)
                    .frame(width: 112, height: 148)
                    .clipShape(.rect(cornerRadius: 20))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20)
                            .strokeBorder(selected.id == theme.id ? Color.accentColor : .primary.opacity(0.12), lineWidth: selected.id == theme.id ? 3 : 1)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if active == theme.id {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .green)
                                .padding(8)
                        }
                    }
                Text(theme.name).font(.caption).lineLimit(1).frame(width: 112)
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(selected.id == theme.id ? .isSelected : [])
        .contextMenu {
            if store.mine.contains(where: { $0.id == theme.id }) {
                Button("Edit", systemImage: "slider.horizontal.3") { editing = theme }
                Button("Delete", systemImage: "trash", role: .destructive) {
                    withAnimation { store.delete(theme) }
                    if selected.id == theme.id { selected = KTheme.presets[0] }
                }
            }
        }
    }

    private func apply() {
        applying = true
        KDevice.tap(.medium)
        Task {
            await store.apply(selected)
            applying = false
        }
    }
}
