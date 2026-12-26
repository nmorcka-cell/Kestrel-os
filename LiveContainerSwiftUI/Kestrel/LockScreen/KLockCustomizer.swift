import SwiftUI

/// Customize the lock screen: saved looks to swipe through, and every part
/// of the clock, words, widgets, buttons and wallpaper. The lock screen
/// behind the sheet changes as you do.
@available(iOS 26.0, *)
struct KLockCustomizer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.self) private var environment
    @ObservedObject private var store = KLockLookStore.shared
    @AppStorage(SettingsKey.lockClock) private var style = 0
    @AppStorage(SettingsKey.lockFont) private var font = 0
    @AppStorage(SettingsKey.lockColor) private var color = 0
    @AppStorage(SettingsKey.lockClockTop) private var isLow = false
    @AppStorage(SettingsKey.lockWidgets) private var picked = "weather,battery,nextAlarm"
    @AppStorage(KLockLook.customColorKey) private var customColor = "FFFFFF"
    @AppStorage(KLockLook.scaleKey) private var scale = 1.0
    @AppStorage(KLockLook.dateKey) private var dateStyle = 0
    @AppStorage(KLockLook.messageKey) private var message = ""
    @AppStorage(KLockLook.leftKey) private var left = KControl.flashlight.rawValue
    @AppStorage(KLockLook.rightKey) private var right = KControl.camera.rawValue
    @AppStorage(KLockLook.dimKey) private var dim = 0.0
    @AppStorage(KLockLook.blurKey) private var blur = 0.0
    @AppStorage(KTheme.animatedKey) private var isAnimated = false
    @State private var anyColor = Color.white

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ScrollView(.horizontal) {
                        HStack(spacing: 14) {
                            Button { store.add(.current()) } label: {
                                VStack(spacing: 8) {
                                    Image(systemName: "plus").font(.title.weight(.semibold))
                                    Text("Save This One").font(.caption).multilineTextAlignment(.center)
                                }
                                .frame(width: 112, height: 160)
                                .background(.quaternary, in: .rect(cornerRadius: 22))
                            }
                            .buttonStyle(PressableStyle())
                            ForEach(store.looks) { look in card(look) }
                        }
                        .padding(.vertical, 6)
                    }
                    .scrollIndicators(.hidden)
                } header: {
                    Text("My Lock Screens")
                } footer: {
                    Text("Save as many as you like and tap one to use it. Press and hold one to delete it.")
                }

                Section("Clock") {
                    ScrollView(.horizontal) {
                        HStack(spacing: 10) {
                            ForEach(KLockFont.allCases) { fontButton($0) }
                        }
                        .padding(.vertical, 4)
                    }
                    .scrollIndicators(.hidden)
                    colorRow
                    Picker("Look", selection: $style) {
                        ForEach(LockClockStyle.allCases) { Text($0.name).tag($0.rawValue) }
                    }
                    LabeledContent("Size") { Slider(value: $scale, in: 0.6...1.3) }
                    Toggle("Lower on the Screen", isOn: $isLow)
                }

                Section("Date and Words") {
                    Picker("Date", selection: $dateStyle) {
                        Text("Monday, June 1").tag(0)
                        Text("Mon Jun 1").tag(1)
                        Text("Hidden").tag(2)
                    }
                    TextField("Your own words under the clock", text: $message)
                }

                Section("Widgets") {
                    ForEach(KLockWidget.allCases) { widget in
                        Toggle(widget.name, isOn: Binding(
                            get: { picked.split(separator: ",").contains(Substring(widget.rawValue)) },
                            set: { on in
                                var list = picked.split(separator: ",").map(String.init)
                                list.removeAll { $0 == widget.rawValue }
                                if on { list.append(widget.rawValue) }
                                picked = list.joined(separator: ",")
                            }))
                    }
                }

                Section("Buttons") {
                    buttonPicker("Left", $left)
                    buttonPicker("Right", $right)
                }

                Section("Wallpaper") {
                    Toggle("Animated", isOn: $isAnimated)
                    LabeledContent("Dim") { Slider(value: $dim, in: 0...0.7) }
                    LabeledContent("Blur") { Slider(value: $blur, in: 0...1) }
                    KWallpaperPicker()
                }
            }
            .navigationTitle("Customize Lock Screen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .onAppear { anyColor = KHex.color(customColor) }
        .onChange(of: anyColor) { _, new in
            let text = KHex.text(new, in: environment)
            guard text != customColor else { return }
            customColor = text
            color = KLockColor.custom
        }
    }

    private var colorRow: some View {
        HStack(spacing: 4) {
            Text("Color")
            Spacer()
            ForEach(KLockColor.colors.indices, id: \.self) { index in
                Button { color = index } label: {
                    Circle()
                        .fill(KLockColor.colors[index])
                        .overlay { Circle().strokeBorder(color == index ? Color.accentColor : .secondary.opacity(0.4), lineWidth: color == index ? 3 : 1) }
                        .frame(width: 28, height: 28)
                        .frame(width: 34, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Color \(index + 1)")
                .accessibilityAddTraits(color == index ? .isSelected : [])
            }
            ColorPicker("Any color", selection: $anyColor, supportsOpacity: false).labelsHidden()
        }
    }

    private func fontButton(_ item: KLockFont) -> some View {
        Button {
            KDevice.tap()
            font = item.rawValue
        } label: {
            VStack(spacing: 4) {
                Text("12").font(item.font(size: 30)).frame(height: 40)
                Text(item.name).font(.caption)
            }
            .frame(width: 78, height: 76)
            .background(font == item.rawValue ? Color.accentColor.opacity(0.25) : .secondary.opacity(0.12), in: .rect(cornerRadius: 16))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(item.name) font")
        .accessibilityAddTraits(font == item.rawValue ? .isSelected : [])
    }

    private func buttonPicker(_ title: String, _ selection: Binding<String>) -> some View {
        Picker(title, selection: selection) {
            Text("None").tag("")
            ForEach(KControl.allCases.filter(\.fitsLockScreen)) { control in
                Label(control.name, systemImage: control.symbol).tag(control.rawValue)
            }
        }
    }

    private func card(_ look: KLockLook) -> some View {
        Button {
            KDevice.tap(.medium)
            withAnimation(.smooth) { look.putOn() }
            anyColor = KHex.color(look.customColor)
        } label: {
            ZStack(alignment: .top) {
                if look.wallpaper == -1 { WallpaperView(index: -1) } else { KWallpaperArt(wall: look.wall) }
                Color.black.opacity(look.dim)
                VStack(spacing: 0) {
                    LockClockText(text: "9:41", size: 38 * look.scale, style: LockClockStyle(rawValue: look.style) ?? .frosted,
                                  font: KLockFont(rawValue: look.font) ?? .rounded,
                                  color: look.color == KLockColor.custom ? KHex.color(look.customColor) : KLockColor.color(look.color))
                    if !look.message.isEmpty { Text(look.message).font(.caption2).lineLimit(1).foregroundStyle(.white) }
                }
                .padding(.horizontal, 8)
                .padding(.top, look.isLow ? 78 : 22)
            }
            .frame(width: 112, height: 160)
            .clipShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Use saved lock screen")
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { store.delete(look) }
        }
    }
}

@available(iOS 26.0, *)
extension KControl {
    /// Controls that make sense as a single button on the lock screen.
    var fitsLockScreen: Bool {
        switch self {
        case .connectivity, .brightness, .volume, .nowPlaying, .focus, .lock, .textSize, .wallpaper, .themes, .windows, .exitButton: return false
        default: return true
        }
    }
}
