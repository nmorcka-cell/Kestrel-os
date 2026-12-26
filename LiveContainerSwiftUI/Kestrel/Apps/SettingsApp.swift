import SwiftUI
import Charts

/// The pages of Kestrel Settings.
@available(iOS 26.0, *)
enum KSettingsPage: String, CaseIterable, Identifiable, Hashable {
    case general, display, wallpaper, homeScreen, lockScreen, controlCenter
    case notifications, focus, screenTime, battery, sounds, multitasking
    case accessibility, search, apps, appManager, jit, theming, container, update, privacy, about

    var id: String { rawValue }

    /// The sidebar's groups, in order.
    static let groups: [[KSettingsPage]] = [
        [.general, .update, .accessibility, .search],
        [.display, .wallpaper, .homeScreen, .lockScreen, .controlCenter, .theming],
        [.notifications, .focus, .screenTime, .sounds, .battery],
        [.multitasking, .apps, .appManager, .jit, .container],
        [.privacy]
    ]

    var title: String {
        switch self {
        case .general: return "General"
        case .display: return "Display & Brightness"
        case .wallpaper: return "Wallpaper"
        case .homeScreen: return "Home Screen & App Library"
        case .lockScreen: return "Lock Screen"
        case .controlCenter: return "Control Center"
        case .notifications: return "Notifications"
        case .focus: return "Focus"
        case .screenTime: return "Screen Time"
        case .battery: return "Battery"
        case .sounds: return "Sounds & Haptics"
        case .multitasking: return "Multitasking & Gestures"
        case .accessibility: return "Accessibility"
        case .search: return "Search"
        case .apps: return "Apps & Signing"
        case .appManager: return "App Manager"
        case .jit: return "JIT"
        case .theming: return "Kestrel Studio (Themes)"
        case .container: return "Apps Engine"
        case .update: return "Software Update"
        case .privacy: return "Privacy & Security"
        case .about: return "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gear"
        case .display: return "sun.max.fill"
        case .wallpaper: return "photo.on.rectangle"
        case .homeScreen: return "apps.ipad"
        case .lockScreen: return "lock.rectangle.stack"
        case .controlCenter: return "switch.2"
        case .notifications: return "bell.badge.fill"
        case .focus: return "moon.fill"
        case .screenTime: return "hourglass"
        case .battery: return "battery.75percent"
        case .sounds: return "speaker.wave.3.fill"
        case .multitasking: return "rectangle.split.2x1"
        case .accessibility: return "accessibility"
        case .search: return "magnifyingglass"
        case .apps: return "signature"
        case .appManager: return "square.stack.3d.up.fill"
        case .jit: return "bolt.fill"
        case .theming: return "paintpalette.fill"
        case .container: return "shippingbox.fill"
        case .update: return "arrow.down.circle.fill"
        case .privacy: return "hand.raised.fill"
        case .about: return "info.circle"
        }
    }

    /// What the page is for, under its title. General shows the logo instead.
    var summary: String? {
        switch self {
        case .general, .about: return nil
        case .display: return "Light or dark, accent color, brightness and text."
        case .wallpaper: return "The picture behind your Home Screen and Lock Screen."
        case .homeScreen: return "Icons, glass and the apps on your Home Screen."
        case .lockScreen: return "The clock, widgets, buttons and your passcode."
        case .controlCenter: return "Quick controls, one swipe from the top right corner."
        case .notifications: return "Banners, alarms and reminders."
        case .focus: return "Keep Kestrel quiet while you do something else."
        case .screenTime: return "How long you use each Kestrel app."
        case .battery: return "Charge level and how it changed today."
        case .sounds: return "App sound in Silent Mode, and light taps."
        case .multitasking: return "Windows, the menu bar, Kestrel Island and ways to leave an app."
        case .accessibility: return "Make Kestrel easier to see and use."
        case .search: return "Where Spotlight looks things up."
        case .apps: return "Install apps, sign them and add tweaks."
        case .appManager: return "Data, identity and options for each installed app."
        case .jit: return "Faster code for the emulators and apps that need it."
        case .theming: return "Themes, icon packs, fonts and shapes."
        case .container: return "Settings of zContainer, which runs your apps."
        case .update: return "New versions of Kestrel OS."
        case .privacy: return "What Kestrel apps can use."
        }
    }

    var color: Color {
        switch self {
        case .general, .about: return .gray
        case .display, .search: return .blue
        case .wallpaper: return .cyan
        case .homeScreen: return .indigo
        case .lockScreen, .privacy: return .blue
        case .controlCenter: return .gray
        case .notifications, .sounds: return .red
        case .focus, .screenTime: return .indigo
        case .battery: return .green
        case .multitasking: return .orange
        case .accessibility: return .blue
        case .apps: return .purple
        case .appManager: return .teal
        case .jit: return .yellow
        case .theming: return .pink
        case .container: return .brown
        case .update: return .gray
        }
    }
}

@available(iOS 26.0, *)
struct SettingsApp: View {
    @Environment(\.kPayload) private var payload
    @AppStorage(SettingsKey.deviceName) private var deviceName = "Kestrel"
    @State private var page: KSettingsPage? = .general
    @State private var search = ""

    private var pages: [KSettingsPage] {
        search.isEmpty ? KSettingsPage.allCases : KSettingsPage.allCases.filter { $0.title.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                Section {
                    HStack(spacing: 14) {
                        KestrelLogo(size: 54)
                        VStack(alignment: .leading) {
                            Text(deviceName).font(.title3.weight(.semibold))
                            Text("Kestrel OS \(KUpdater.currentVersion)").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .tag(KSettingsPage.about)
                }
                // Kestrel OS 4.4: pages in groups, like a real Settings app.
                ForEach(KSettingsPage.groups, id: \.self) { group in
                    let items = group.filter { pages.contains($0) }
                    if !items.isEmpty {
                        Section {
                            ForEach(items) { item in
                                Label {
                                    Text(item.title)
                                } icon: {
                                    KSymbolTile(symbol: item.symbol, color: item.color)
                                }
                                .tag(item)
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Search")
            .navigationTitle("Settings")
            .kPage()
        } detail: {
            NavigationStack {
                KSettingsDetail(page: page ?? .general)
            }
        }
        .onAppear {
            switch payload {
            case "about": page = .about
            case "battery": page = .battery
            case "screentime": page = .screenTime
            case "wallpaper": page = .wallpaper
            case "focus": page = .focus
            case "jit": page = .jit
            case "apps": page = .appManager
            case "themes": page = .theming
            case "container": page = .container
            case "update": page = .update
            case "exit": page = .multitasking
            default: break
            }
        }
    }
}

@available(iOS 26.0, *)
struct KSettingsDetail: View {
    let page: KSettingsPage
    @EnvironmentObject private var os: OSState
    @ObservedObject private var battery = KBattery.shared
    @AppStorage(SettingsKey.accent) private var accent = 0
    @AppStorage(SettingsKey.appearance) private var appearance = 0
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @AppStorage(SettingsKey.deviceName) private var deviceName = "Kestrel"
    @AppStorage(SettingsKey.glassLook) private var glassLook = 0
    @AppStorage(SettingsKey.iconStyle) private var iconStyle = 0
    @AppStorage(SettingsKey.textSize) private var textSize = 2
    @AppStorage(SettingsKey.boldText) private var boldText = false
    @AppStorage(SettingsKey.reduceTransparency) private var reduceTransparency = false
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @AppStorage(SettingsKey.banners) private var banners = true
    @AppStorage(SettingsKey.windowing) private var windowing = true
    @AppStorage(SettingsKey.menuBar) private var menuBar = true
    @AppStorage(SettingsKey.searchEngine) private var engine = 0
    @AppStorage("os.lockAtLaunch") private var lockAtLaunch = true
    @State private var confirmReset = false
    @State private var hiddenIcons = KestrelHomeApps.hidden

    var body: some View {
        Form {
            if let summary = page.summary {
                Section { KPageHeader(title: page.title, text: summary, symbol: page.symbol, color: page.color) }
            } else if page == .general || page == .about {
                Section { aboutHeader }
            }
            switch page {
            case .general, .about:
                about
                KTinkerRestore()
            case .display:
                display
                KDisplayFilterSection()
            case .wallpaper: Section("Wallpaper") { KWallpaperPicker() }
            case .homeScreen: homeScreen
            case .lockScreen:
                lockScreen
                KPasscodeSection()
            case .controlCenter: controlCenter
            case .notifications: notifications
            case .focus: focus
            case .screenTime: screenTime
            case .battery: batteryPage
            case .sounds:
                KSoundSection()
                Section { Toggle("Haptic taps", isOn: $haptics) } footer: { Text("Light taps when you press buttons, change controls and get banners.") }
            case .multitasking: multitasking
            case .accessibility: accessibility
            case .search: searchPage
            case .apps:
                KSignSettingsSection()
                Section {
                    PerchLocalInstallButton()
                } header: {
                    Text("Tweaks")
                } footer: {
                    Text("Pick a .deb or .dylib from Files, then choose which apps get it.")
                }
            case .appManager: KAppManagerPage()
            case .jit: KJITPage()
            case .theming: KStudioPage()
            case .update: KSoftwareUpdatePage()
            case .container:
                Section {
                    containerLink("General", "gearshape", .general)
                    containerLink("Appearance", "paintbrush", .appearance)
                    containerLink("Home Screen Wallpaper & Tendies", "photo.stack", .wallpaper)
                    containerLink("Animations", "wand.and.stars", .animation)
                    containerLink("Apps", "square.grid.2x2", .apps)
                    containerLink("Advanced", "wrench.and.screwdriver", .advanced)
                    // Only for people who also use the Zeus app.
                    if KSignSettingsSection.usesZeus { containerLink("Zeus App", "bolt.horizontal", .zeus) }
                } footer: {
                    Text("Signing, multitasking, tweaks, data folders and the other options of zContainer, the engine that runs your apps, now live here in Settings.")
                }
            case .privacy: privacy
            }
        }
        .navigationTitle(page.title)
        .kPage()
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Pages

    private var aboutHeader: some View {
        VStack(spacing: 10) {
            KestrelLogo(size: 84)
            Text(deviceName).font(.title2.bold())
            Text("Kestrel OS \(KUpdater.currentVersion)").font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private func containerLink(_ title: String, _ symbol: String, _ page: SettingsPage) -> some View {
        NavigationLink {
            SettingsPageView(page: page)
                .environmentObject(DataManager.shared.model)
                .navigationTitle(title)
                .kPage()
        } label: {
            Label(title, systemImage: symbol)
        }
    }

    @ViewBuilder private var about: some View {
        Section {
            HStack { Text("Name"); Spacer(); TextField("Name", text: $deviceName).multilineTextAlignment(.trailing) }
            row("Software", "Kestrel OS \(KUpdater.currentVersion)")
            row("Runs on", "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
            row("Model", UIDevice.current.model)
            row("Battery", "\(battery.percent)%")
            row("Kestrel storage", storageText)
        }
        Section {
            NavigationLink("Credits & Licenses") { CreditsApp() }
        } footer: {
            Text("Kestrel OS is an app with its own original design, made to feel like the newest iPadOS. It runs real apps with zContainer and LiveContainer under the GNU AGPL v3.0.")
        }
    }

    @ViewBuilder private var display: some View {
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
                HStack(spacing: 0) {
                    ForEach(Theme.accents.indices, id: \.self) { i in
                        Button { withAnimation(.snappy) { accent = i } } label: {
                            Circle().fill(Theme.accents[i].color.gradient)
                                .frame(width: 28, height: 28)
                                .padding(4)
                                .overlay { Circle().strokeBorder(Theme.accents[i].color, lineWidth: 2).opacity(accent == i ? 1 : 0) }
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel(Theme.accents[i].name)
                        .accessibilityAddTraits(accent == i ? .isSelected : [])
                    }
                }
            }
        }
        Section("Brightness") {
            HStack {
                Image(systemName: "sun.min")
                Slider(value: $os.brightness, in: 0.05...1)
                Image(systemName: "sun.max.fill")
            }
        }
        Section("Text") {
            Picker("Text Size", selection: $textSize) {
                ForEach(KTextSize.names.indices, id: \.self) { Text(KTextSize.names[$0]).tag($0) }
            }
            Toggle("Bold Text", isOn: $boldText)
            Toggle("24-Hour Time", isOn: $use24h)
        }
    }

    @ViewBuilder private var homeScreen: some View {
        Section {
            Picker("Glass", selection: $glassLook) {
                ForEach(GlassLook.allCases) { Text($0.name).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            Picker("Kestrel icon style", selection: $iconStyle) {
                ForEach(IconStyle.allCases) { Text($0.name).tag($0.rawValue) }
            }
        } header: {
            Text("Liquid Glass")
        } footer: {
            Text("Kestrel's own icons follow this style. Edit the Home Screen (tap Edit, then Customize) for the rest of the icons and the Home Screen's own look.")
        }
        Section {
            ForEach(KestrelHomeApps.ids, id: \.self) { id in
                if let app = AppID(rawValue: id) {
                    HStack {
                        AppIcon(app: app, size: 30)
                        Text(app.name)
                        Spacer()
                        if hiddenIcons.contains(id) {
                            Button("Add to Home Screen") {
                                KestrelBridge.shared.restoreHomeIcon?(id)
                                hiddenIcons = KestrelHomeApps.hidden
                            }
                            .buttonStyle(.borderless)
                        } else {
                            Text("On Home Screen").foregroundStyle(.secondary).font(.caption)
                        }
                    }
                }
            }
        } header: {
            Text("Kestrel Apps")
        } footer: {
            Text("Remove a Kestrel app from the Home Screen in edit mode. It stays in Spotlight, and you can add it back here.")
        }
        Section {
            Text("Tap Edit on the Home Screen, then Add Kestrel Widget, for clock, weather, calendar, battery, music, reminders, notes, photos and Screen Time widgets.")
                .font(.callout)
        } header: {
            Text("Widgets")
        }
    }

    @ViewBuilder private var lockScreen: some View {
        Section {
            Button("Customize Lock Screen") {
                os.lock()
                os.customizingLock = true
            }
            Toggle("Show lock screen when Kestrel OS opens", isOn: $lockAtLaunch)
            Button("Lock Now") { os.lock() }
        } footer: {
            Text("On the lock screen, press and hold the clock to customize it.")
        }
    }

    @ViewBuilder private var controlCenter: some View {
        Section {
            Button("Edit Control Center", systemImage: "slider.horizontal.3") {
                os.editControlCenter = true
                os.toggleControlCenter(true)
            }
            Button("Reset Control Center", systemImage: "arrow.counterclockwise") { KControlCenterStore.shared.reset() }
        } footer: {
            Text("Swipe down from the top right corner to open Control Center. Press and hold a control there to move, resize, add or remove controls, and swipe sideways for more pages.")
        }
    }

    @ViewBuilder private var notifications: some View {
        Section {
            Toggle("Show Banners", isOn: $banners)
            Button("Clear All Notifications", role: .destructive) { KNotificationStore.shared.clear() }
            Button("Allow Alarms and Reminders to Ring") { KLocalAlerts.requestPermission() }
        } footer: {
            Text("Swipe down from the top left corner for Notification Center. Alarms, timers, reminders and events also ring as real iOS notifications.")
        }
    }

    @ViewBuilder private var focus: some View {
        Section {
            Button {
                withAnimation { os.focus = nil }
            } label: {
                HStack { Label("Off", systemImage: "xmark.circle"); Spacer(); if os.focus == nil { Image(systemName: "checkmark") } }
            }
            ForEach(KFocus.allCases) { item in
                Button {
                    withAnimation { os.focus = item }
                } label: {
                    HStack {
                        Label(item.name, systemImage: item.symbol).foregroundStyle(item.color)
                        Spacer()
                        if os.focus == item { Image(systemName: "checkmark") }
                    }
                }
            }
        } footer: {
            Text("While a Focus is on, Kestrel banners stay quiet (timers still show), and the Focus shows in the status bar and on the lock screen.")
        }
    }

    @ViewBuilder private var screenTime: some View {
        let today = KScreenTime.usage(on: Date()).sorted { $0.value > $1.value }
        Section("Today") {
            Text(KScreenTime.format(KScreenTime.total(on: Date()))).font(.largeTitle.bold())
            if !today.isEmpty {
                Chart(today.prefix(8), id: \.key) { item in
                    BarMark(x: .value("Minutes", Double(item.value) / 60), y: .value("App", KScreenTime.displayName(item.key)))
                        .foregroundStyle(Color.purple.gradient)
                }
                .frame(height: CGFloat(min(today.count, 8)) * 34 + 20)
            }
        }
        Section("Last 7 Days") {
            let days = (0..<7).reversed().compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: Date()) }
            Chart(days, id: \.self) { day in
                BarMark(x: .value("Day", day, unit: .day), y: .value("Minutes", Double(KScreenTime.total(on: day)) / 60))
                    .foregroundStyle(Color.indigo.gradient)
            }
            .frame(height: 180)
        }
        Section {
            EmptyView()
        } footer: {
            Text("Screen Time counts time in Kestrel's own apps and on the Home Screen. Time inside apps you run from the Home Screen isn't counted.")
        }
    }

    @ViewBuilder private var batteryPage: some View {
        Section {
            HStack {
                Image(systemName: battery.symbol).font(.largeTitle).foregroundStyle(battery.level < 0.2 ? .red : .green)
                VStack(alignment: .leading) {
                    Text("\(battery.percent)%").font(.largeTitle.bold())
                    Text(battery.isCharging ? "Charging" : "On battery").foregroundStyle(.secondary)
                }
            }
            if let minutes = battery.minutesToFull {
                row("Time to full", "\(minutes / 60)h \(minutes % 60)m")
            }
            row("Low Power Mode", battery.lowPower ? "On" : "Off")
        } footer: {
            Text("Low Power Mode is changed in the Settings app on your iPad.")
        }
        Section("Last 24 Hours") {
            let points = KBatteryHistory.load()
            if points.count < 2 {
                Text("Kestrel OS records the battery each hour while it's open. Check back later.").foregroundStyle(.secondary)
            } else {
                Chart(points) { point in
                    AreaMark(x: .value("Time", point.date), y: .value("Level", point.level * 100))
                        .foregroundStyle(Color.green.opacity(0.35).gradient)
                    LineMark(x: .value("Time", point.date), y: .value("Level", point.level * 100))
                        .foregroundStyle(.green)
                }
                .chartYScale(domain: 0...100)
                .frame(height: 180)
            }
        }
        Section("Kestrel Apps by Use Today") {
            let usage = KScreenTime.usage(on: Date()).sorted { $0.value > $1.value }
            let total = max(1, usage.reduce(0) { $0 + $1.value })
            ForEach(usage.prefix(8), id: \.key) { item in
                HStack {
                    Text(KScreenTime.displayName(item.key))
                    Spacer()
                    Text("\(item.value * 100 / total)%").foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private var multitasking: some View {
        Section {
            Toggle("Floating Windows", isOn: $windowing)
            Toggle("Top Menu Bar", isOn: $menuBar)
        } footer: {
            Text("With Windowed Apps on, Kestrel apps open in windows you can move, resize, tile and minimize. Drag a window's title bar; flick it to an edge to tile it, up to fill the screen or down to minimize it. Hold the green button for tiling. With it off, apps open full screen: swipe up on the bar at the bottom to go home, sideways to switch apps, or up and hold to see all apps.")
        }
        KExitButtonSection()
    }

    @ViewBuilder private var accessibility: some View {
        Section("Vision") {
            Picker("Text Size", selection: $textSize) {
                ForEach(KTextSize.names.indices, id: \.self) { Text(KTextSize.names[$0]).tag($0) }
            }
            Toggle("Bold Text", isOn: $boldText)
            Toggle("Reduce Transparency", isOn: Binding(get: { reduceTransparency }, set: { on in
                reduceTransparency = on
                if on { glassLook = GlassLook.frosted.rawValue }
            }))
        }
        Section {
            Text("Glide's Reader shows any web page in large, clear text and can read it aloud. Open it from the … menu in Glide.")
                .font(.callout)
        } header: {
            Text("Reading")
        }
    }

    @ViewBuilder private var searchPage: some View {
        Section("Search Engine") {
            Picker("Search Engine", selection: $engine) {
                ForEach(KBrowserSearch.engines.indices, id: \.self) { Text(KBrowserSearch.engines[$0].0).tag($0) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
    }

    @ViewBuilder private var privacy: some View {
        Section {
            Button { os.lock() } label: { Label("Lock Now", systemImage: "lock.fill") }
            Button { os.boot() } label: { Label("Restart Kestrel OS", systemImage: "arrow.clockwise") }
        }
        Section {
            Button("Erase Kestrel Settings", role: .destructive) { confirmReset = true }
        } footer: {
            Text("Resets Kestrel OS's own settings. Your notes, photos, files, music, apps, their data, tweaks and the certificate are not touched.")
        }
        .confirmationDialog("Erase Kestrel OS's settings?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Erase Settings", role: .destructive) {
                for key in SettingsKey.all { UserDefaults.standard.removeObject(forKey: key) }
                os.boot()
            }
        }
    }

    // MARK: Helpers

    private func row(_ label: String, _ value: String) -> some View {
        HStack { Text(label); Spacer(); Text(value).foregroundStyle(.secondary) }
    }

    private var storageText: String {
        var total: Int64 = 0
        if let walker = FileManager.default.enumerator(at: KStore.root, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let url as URL in walker {
                total += Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
            }
        }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }
}
