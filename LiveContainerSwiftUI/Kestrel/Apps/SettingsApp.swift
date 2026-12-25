import SwiftUI

@available(iOS 26.0, *)
struct SettingsApp: View {
    @EnvironmentObject private var os: OSState
    @AppStorage(SettingsKey.wallpaper) private var wallpaper = 0
    @AppStorage(SettingsKey.accent) private var accent = 0
    @AppStorage(SettingsKey.appearance) private var appearance = 0
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @AppStorage(SettingsKey.showLabels) private var showLabels = true
    @AppStorage(SettingsKey.deviceName) private var deviceName = "Kestrel"
    @AppStorage(SettingsKey.glassLook) private var glassLook = 0
    @AppStorage(SettingsKey.iconStyle) private var iconStyle = 0
    @AppStorage(SettingsKey.lockClock) private var lockClock = 0
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        KestrelLogo(size: 56)
                        VStack(alignment: .leading) {
                            TextField("Device name", text: $deviceName)
                                .font(.title3.weight(.semibold))
                            Text("Kestrel OS 3.5").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Wallpaper") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 12)], spacing: 12) {
                        ForEach(Theme.wallpapers.indices, id: \.self) { i in
                            Button {
                                withAnimation { wallpaper = i }
                            } label: {
                                VStack(spacing: 6) {
                                    WallpaperView(index: i)
                                        .frame(height: 110)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .stroke(wallpaper == i ? Theme.accent(accent) : Color.clear, lineWidth: 3)
                                        )
                                    Text(Theme.wallpapers[i].name)
                                        .font(.caption)
                                        .foregroundStyle(.primary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Appearance") {
                    Picker("Mode", selection: $appearance) {
                        Text("Automatic").tag(0)
                        Text("Light").tag(1)
                        Text("Dark").tag(2)
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("Accent")
                        Spacer()
                        ForEach(Theme.accents.indices, id: \.self) { i in
                            Circle()
                                .fill(Theme.accents[i].color)
                                .frame(width: 26, height: 26)
                                .overlay(
                                    Image(systemName: "checkmark")
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                        .opacity(accent == i ? 1 : 0)
                                )
                                .onTapGesture { withAnimation { accent = i } }
                                .accessibilityLabel(Theme.accents[i].name)
                        }
                    }

                    Toggle("Show app names", isOn: $showLabels)
                }

                Section {
                    Picker("Glass", selection: $glassLook) {
                        ForEach(GlassLook.allCases) { look in
                            Text(look.name).tag(look.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Icon style")
                        HStack(spacing: 14) {
                            ForEach(IconStyle.allCases) { style in
                                Button {
                                    withAnimation(.bouncy) { iconStyle = style.rawValue }
                                } label: {
                                    VStack(spacing: 6) {
                                        ZStack {
                                            WallpaperView(index: wallpaper)
                                            AppIcon(app: .perch, size: 46, styleOverride: style)
                                        }
                                        .frame(width: 66, height: 66)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .stroke(iconStyle == style.rawValue ? Theme.accent(accent) : Color.clear, lineWidth: 3)
                                        )
                                        Text(style.name)
                                            .font(.caption)
                                            .foregroundStyle(.primary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(style.name) icons")
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    Picker("Lock screen clock", selection: $lockClock) {
                        ForEach(LockClockStyle.allCases) { style in
                            Text(style.name).tag(style.rawValue)
                        }
                    }
                } header: {
                    Text("Liquid Glass")
                } footer: {
                    Text("Frosted glass is easier to read. Clear glass shows more of your wallpaper. Pull down from the top edge for Control Center.")
                }

                KestrelInstallAppSection()

                KestrelCertificateSection()

                Section("Date & Time") {
                    Toggle("24-hour time", isOn: $use24h)
                }

                Section("Security") {
                    Button {
                        os.lock()
                    } label: {
                        Label("Lock now", systemImage: "lock.fill")
                    }
                    Button {
                        os.boot()
                    } label: {
                        Label("Restart", systemImage: "arrow.clockwise")
                    }
                }

                Section {
                    Button("Erase all settings and data", role: .destructive) {
                        confirmReset = true
                    }
                } footer: {
                    Text("Resets Kestrel OS's own settings on this device. Apps installed in Apps, their data, tweaks and the certificate are not touched.")
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog("Erase everything in Kestrel OS?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Erase All", role: .destructive) {
                    for key in SettingsKey.all {
                        UserDefaults.standard.removeObject(forKey: key)
                    }
                    os.boot()
                }
            }
        }
    }
}
