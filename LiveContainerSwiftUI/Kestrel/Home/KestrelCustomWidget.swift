import SwiftUI
import PhotosUI

/// A widget the person designs: text, a photo, the time or date, battery and
/// up to four app shortcuts, on a background they pick. Stored by the uuid at
/// the end of its widget id ("kcustom-2x2-<uuid>").
struct KCustomWidgetConfig: Codable, Hashable {
    var title: String = "My Widget"
    var text: String = ""
    var showTime: Bool = true
    var showDate: Bool = true
    var showBattery: Bool = false
    var background: Int = 0
    var colorA: [Double] = [0.20, 0.30, 0.85]
    var colorB: [Double] = [0.85, 0.35, 0.60]
    var textColor: Int = 0
    var hasPhoto: Bool = false
    var shortcuts: [String] = []
    var fontStyle: Int = 0

    static func key(_ widgetID: String) -> String { "kestrel.customWidget." + uuid(widgetID) }

    static func uuid(_ widgetID: String) -> String {
        String(widgetID.split(separator: "-", maxSplits: 2).last ?? Substring(widgetID))
    }

    static func load(_ widgetID: String) -> KCustomWidgetConfig {
        guard let data = UserDefaults.standard.data(forKey: key(widgetID)),
              let config = try? JSONDecoder().decode(KCustomWidgetConfig.self, from: data) else {
            return KCustomWidgetConfig()
        }
        return config
    }

    func save(_ widgetID: String) {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key(widgetID))
        }
        NotificationCenter.default.post(name: .kestrelCustomWidgetChanged, object: widgetID)
    }

    static func photoURL(_ widgetID: String) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folder = docs.appendingPathComponent("Kestrel/Data/Widgets", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(uuid(widgetID) + ".jpg")
    }

    static let backgrounds = ["Gradient", "Glass", "Photo", "Solid"]
    static let fonts = ["Rounded", "Serif", "Mono", "Bold"]
}

extension Notification.Name {
    static let kestrelCustomWidgetChanged = Notification.Name("kestrel.customWidgetChanged")
}

/// Shown on the Home Screen.
@available(iOS 26.0, *)
struct KCustomWidgetView: View {
    let id: String
    let wide: Bool
    let size: CGSize
    @State private var config: KCustomWidgetConfig
    @State private var photo: UIImage?
    @ObservedObject private var battery = KBattery.shared

    init(id: String, wide: Bool, size: CGSize) {
        self.id = id
        self.wide = wide
        self.size = size
        _config = State(initialValue: KCustomWidgetConfig.load(id))
        _photo = State(initialValue: UIImage(contentsOfFile: KCustomWidgetConfig.photoURL(id).path))
    }

    private func color(_ v: [Double]) -> Color {
        v.count == 3 ? Color(red: v[0], green: v[1], blue: v[2]) : .blue
    }

    private var font: Font.Design {
        switch config.fontStyle {
        case 1: return .serif
        case 2: return .monospaced
        default: return .rounded
        }
    }

    var body: some View {
        ZStack {
            background
            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 4) {
                    if !config.title.isEmpty {
                        Text(config.title).font(.system(.headline, design: font).weight(config.fontStyle == 3 ? .black : .semibold)).lineLimit(1)
                    }
                    if config.showTime {
                        Text(context.date, format: .dateTime.hour().minute())
                            .font(.system(size: wide ? 40 : 32, weight: config.fontStyle == 3 ? .black : .bold, design: font))
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                    }
                    if config.showDate {
                        Text(context.date, format: .dateTime.weekday(.wide).month().day())
                            .font(.system(.caption, design: font))
                            .opacity(0.85)
                    }
                    if !config.text.isEmpty {
                        Text(config.text).font(.system(.footnote, design: font)).lineLimit(wide ? 3 : 2).opacity(0.9)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        if config.showBattery {
                            Label("\(battery.percent)%", systemImage: battery.symbol)
                                .font(.system(.caption, design: font).weight(.semibold))
                        }
                        Spacer(minLength: 0)
                        ForEach(config.shortcuts.prefix(wide ? 4 : 2), id: \.self) { app in
                            if let appID = AppID(rawValue: app) {
                                Button {
                                    KestrelBridge.shared.openKestrelApp(appID, payload: nil, newWindow: false)
                                } label: {
                                    Image(systemName: appID.symbol)
                                        .font(.system(size: 14, weight: .semibold))
                                        .frame(width: 30, height: 30)
                                        .background(.white.opacity(0.22), in: Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .foregroundStyle(config.textColor == 1 ? Color.black : Color.white)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onReceive(NotificationCenter.default.publisher(for: .kestrelCustomWidgetChanged)) { note in
            guard (note.object as? String) == id else { return }
            config = KCustomWidgetConfig.load(id)
            photo = UIImage(contentsOfFile: KCustomWidgetConfig.photoURL(id).path)
        }
    }

    @ViewBuilder private var background: some View {
        switch config.background {
        case 1:
            Color.clear.kestrelGlass(RoundedRectangle(cornerRadius: 26, style: .continuous))
        case 2:
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill().frame(width: size.width, height: size.height).clipped()
                LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
            } else {
                LinearGradient(colors: [color(config.colorA), color(config.colorB)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        case 3:
            color(config.colorA)
        default:
            LinearGradient(colors: [color(config.colorA), color(config.colorB)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

/// The editor, shown when a custom widget is added or edited.
@available(iOS 26.0, *)
struct KCustomWidgetEditor: View {
    let id: String
    @Environment(\.dismiss) private var dismiss
    @State private var config: KCustomWidgetConfig
    @State private var a: Color
    @State private var b: Color
    @State private var pick: PhotosPickerItem?
    @State private var photo: UIImage?

    init(id: String) {
        self.id = id
        let c = KCustomWidgetConfig.load(id)
        _config = State(initialValue: c)
        func color(_ v: [Double], _ fallback: Color) -> Color {
            v.count == 3 ? Color(red: v[0], green: v[1], blue: v[2]) : fallback
        }
        _a = State(initialValue: color(c.colorA, .blue))
        _b = State(initialValue: color(c.colorB, .pink))
        _photo = State(initialValue: UIImage(contentsOfFile: KCustomWidgetConfig.photoURL(id).path))
    }

    private var wide: Bool { id.contains("-4x2-") }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        KCustomWidgetView(id: id, wide: wide, size: wide ? CGSize(width: 330, height: 155) : CGSize(width: 155, height: 155))
                            .id(config)
                            .allowsHitTesting(false)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }
                Section("Text") {
                    TextField("Title", text: $config.title)
                    TextField("Your text", text: $config.text, axis: .vertical)
                    Picker("Font", selection: $config.fontStyle) {
                        ForEach(KCustomWidgetConfig.fonts.indices, id: \.self) { Text(KCustomWidgetConfig.fonts[$0]).tag($0) }
                    }
                    Picker("Text color", selection: $config.textColor) {
                        Text("White").tag(0)
                        Text("Black").tag(1)
                    }
                }
                Section("Show") {
                    Toggle("Time", isOn: $config.showTime)
                    Toggle("Date", isOn: $config.showDate)
                    Toggle("Battery", isOn: $config.showBattery)
                }
                Section("Background") {
                    Picker("Background", selection: $config.background) {
                        ForEach(KCustomWidgetConfig.backgrounds.indices, id: \.self) { Text(KCustomWidgetConfig.backgrounds[$0]).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if config.background == 0 || config.background == 3 {
                        ColorPicker("Color", selection: $a, supportsOpacity: false)
                    }
                    if config.background == 0 {
                        ColorPicker("Second color", selection: $b, supportsOpacity: false)
                    }
                    if config.background == 2 {
                        PhotosPicker(selection: $pick, matching: .images) {
                            Label(photo == nil ? "Choose a Photo" : "Change Photo", systemImage: "photo")
                        }
                    }
                }
                Section {
                    ForEach(AppID.allCases, id: \.self) { app in
                        Button {
                            if let i = config.shortcuts.firstIndex(of: app.rawValue) {
                                config.shortcuts.remove(at: i)
                            } else if config.shortcuts.count < 4 {
                                config.shortcuts.append(app.rawValue)
                            }
                        } label: {
                            HStack {
                                Label(app.name, systemImage: app.symbol)
                                Spacer()
                                if config.shortcuts.contains(app.rawValue) {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                } header: {
                    Text("App Shortcuts")
                } footer: {
                    Text("Pick up to four. A small widget shows the first two.")
                }
            }
            .navigationTitle("Edit Widget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        save()
                        dismiss()
                    }
                }
            }
            .onChange(of: a) { _, _ in save() }
            .onChange(of: b) { _, _ in save() }
            .onChange(of: config) { _, _ in save() }
            .onChange(of: pick) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data),
                       let jpeg = image.jpegData(compressionQuality: 0.85) {
                        try? jpeg.write(to: KCustomWidgetConfig.photoURL(id), options: .atomic)
                        photo = image
                        config.hasPhoto = true
                        save()
                    }
                    pick = nil
                }
            }
        }
    }

    private func components(_ color: Color) -> [Double] {
        var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0, al: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &bl, alpha: &al)
        return [Double(max(0, min(1, r))), Double(max(0, min(1, g))), Double(max(0, min(1, bl)))]
    }

    private func save() {
        config.colorA = components(a)
        config.colorB = components(b)
        config.save(id)
    }
}

/// Wraps the widget id for `.sheet(item:)`.
struct KCustomWidgetSheetItem: Identifiable {
    let id: String
}
