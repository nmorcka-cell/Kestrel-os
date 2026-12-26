import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
import CoreMotion

/// The photo used as wallpaper, kept in Documents/Kestrel.
@available(iOS 26.0, *)
enum KWallpaperPhoto {
    static var url: URL { KStore.root.appendingPathComponent("wallpaper.jpg") }

    private static var cache: UIImage?
    private static var cacheDate: Date?

    static var image: UIImage? {
        let date = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        if let cache, cacheDate == date { return cache }
        cache = UIImage(contentsOfFile: url.path)
        cacheDate = date
        return cache
    }

    /// Saves a photo as the wallpaper and switches to it.
    static func set(_ data: Data) {
        guard let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.9) else { return }
        _ = KStore.folder("Data")
        try? jpeg.write(to: url, options: .atomic)
        cache = nil
        UserDefaults.standard.set(-1, forKey: SettingsKey.wallpaper)
    }
}

/// The device's tilt, for the moving wallpaper.
@available(iOS 26.0, *)
@MainActor
final class KMotion: ObservableObject {
    static let shared = KMotion()
    @Published var x: Double = 0.5
    @Published var y: Double = 0.5
    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion, let self else { return }
            let roll = max(-0.6, min(0.6, motion.attitude.roll))
            let pitch = max(-0.6, min(0.6, motion.attitude.pitch - 0.6))
            self.x = 0.5 + roll / 1.2
            self.y = 0.5 + pitch / 1.2
        }
    }
}

/// Pick a gradient or a photo as the wallpaper.
@available(iOS 26.0, *)
struct KWallpaperPicker: View {
    @AppStorage(SettingsKey.wallpaper) private var wallpaper = 0
    @AppStorage(SettingsKey.accent) private var accent = 0
    @AppStorage(SettingsKey.parallax) private var parallax = true
    @AppStorage("os.wallpaperFollowsHome") private var followsHome = true
    @State private var pick: PhotosPickerItem?
    @State private var importing = false
    @State private var making = false
    @State private var homeMessage: String?
    @State private var settingHome = false

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 12)], spacing: 12) {
            ForEach(Theme.wallpapers.indices, id: \.self) { i in
                Button {
                    choose(i)
                } label: {
                    tile(index: i, name: Theme.wallpapers[i].name)
                }
                .buttonStyle(.plain)
            }
            Button {
                making = true
            } label: {
                VStack(spacing: 6) {
                    ZStack {
                        WallpaperView(index: -2)
                        Image(systemName: "paintbrush.fill").font(.title2).foregroundStyle(.white).shadow(radius: 3)
                    }
                    .frame(height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(wallpaper == -2 ? Theme.accent(accent) : Color.clear, lineWidth: 3))
                    Text("Make Your Own").font(.caption).foregroundStyle(.primary)
                }
            }
            .buttonStyle(.plain)
            PhotosPicker(selection: $pick, matching: .images) {
                VStack(spacing: 6) {
                    ZStack {
                        if wallpaper == -1 {
                            WallpaperView(index: -1)
                        } else {
                            Color.secondary.opacity(0.15)
                            Image(systemName: "photo.badge.plus").font(.title)
                        }
                    }
                    .frame(height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(wallpaper == -1 ? Theme.accent(accent) : Color.clear, lineWidth: 3)
                    )
                    Text("Photo").font(.caption).foregroundStyle(.primary)
                }
            }
            .buttonStyle(.plain)
            Button {
                importing = true
            } label: {
                VStack(spacing: 6) {
                    ZStack {
                        Color.secondary.opacity(0.15)
                        Image(systemName: "folder.badge.plus").font(.title)
                    }
                    .frame(height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Text("From Files").font(.caption).foregroundStyle(.primary)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    KWallpaperPhoto.set(data)
                    wallpaper = -1
                    if followsHome { await applyToHome(photo: data) }
                }
                pick = nil
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), UIImage(data: data) != nil else {
                homeMessage = "That file isn't a picture Kestrel OS can read."
                return
            }
            KWallpaperPhoto.set(data)
            wallpaper = -1
            if followsHome { Task { await applyToHome(photo: data) } }
        }
        .sheet(isPresented: $making) {
            KWallpaperMaker { saved in
                if saved { choose(-2) }
            }
        }
        .alert(homeMessage ?? "", isPresented: Binding(get: { homeMessage != nil }, set: { if !$0 { homeMessage = nil } })) {
            Button("OK", role: .cancel) {}
        }
        Toggle("Move with the device (parallax)", isOn: $parallax)
        Toggle("Use on the Home Screen too", isOn: $followsHome)
        Button {
            Task { await applyToHome(photo: nil) }
        } label: {
            if settingHome {
                HStack { Text("Setting Home Screen…"); Spacer(); ProgressView() }
            } else {
                Label("Set Home Screen to This Wallpaper", systemImage: "apps.ipad")
            }
        }
        .disabled(settingHome)
    }

    private func tile(index i: Int, name: String) -> some View {
        VStack(spacing: 6) {
            WallpaperView(index: i)
                .frame(height: 110)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(wallpaper == i ? Theme.accent(accent) : Color.clear, lineWidth: 3)
                )
            Text(name)
                .font(.caption)
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
    }

    private func choose(_ i: Int) {
        withAnimation { wallpaper = i }
        if followsHome { Task { await applyToHome(photo: nil) } }
    }

    /// Puts the chosen wallpaper on the real Home Screen as well.
    @MainActor
    private func applyToHome(photo: Data?) async {
        guard let setter = KestrelBridge.shared.setHomeWallpaper else { return }
        settingHome = true
        defer { settingHome = false }
        let data: Data?
        if let photo {
            data = photo
        } else if wallpaper == -1, let image = KWallpaperPhoto.image {
            data = image.jpegData(compressionQuality: 0.92)
        } else {
            data = KWallpaperRender.png(index: wallpaper)
        }
        guard let data else {
            homeMessage = "Couldn't draw that wallpaper."
            return
        }
        if !(await setter(data)) {
            homeMessage = "Couldn't set the Home Screen wallpaper."
        }
    }
}

/// Renders a Kestrel wallpaper to an image the size of the screen.
@available(iOS 26.0, *)
enum KWallpaperRender {
    @MainActor
    static func png(index: Int) -> Data? {
        let bounds = UIScreen.main.bounds
        let side = max(bounds.width, bounds.height)
        let renderer = ImageRenderer(content: KWallpaperArt(wall: Theme.wallpaper(index)).frame(width: side, height: side))
        renderer.scale = UIScreen.main.scale
        return renderer.uiImage?.pngData()
    }
}

/// Make a wallpaper: pick a style and three colors.
@available(iOS 26.0, *)
struct KWallpaperMaker: View {
    var onDone: (Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var style: WallStyle = Theme.custom.style
    @State private var a: Color = Theme.custom.colors[0]
    @State private var b: Color = Theme.custom.colors[1]
    @State private var c: Color = Theme.custom.glow

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    KWallpaperArt(wall: Wallpaper(name: "Custom", colors: [a, b], glow: c, style: style))
                        .frame(height: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .listRowInsets(EdgeInsets())
                }
                Section("Style") {
                    Picker("Style", selection: $style) {
                        ForEach(WallStyle.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Colors") {
                    ColorPicker("First color", selection: $a, supportsOpacity: false)
                    ColorPicker("Second color", selection: $b, supportsOpacity: false)
                    ColorPicker("Highlight", selection: $c, supportsOpacity: false)
                    Button("Shuffle Colors") {
                        a = Color(hue: .random(in: 0...1), saturation: .random(in: 0.5...0.9), brightness: .random(in: 0.25...0.8))
                        b = Color(hue: .random(in: 0...1), saturation: .random(in: 0.5...0.9), brightness: .random(in: 0.4...0.95))
                        c = Color(hue: .random(in: 0...1), saturation: .random(in: 0.3...0.7), brightness: 1)
                        style = WallStyle.allCases.randomElement() ?? .mesh
                    }
                }
            }
            .navigationTitle("Make a Wallpaper")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDone(false); dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use") {
                        let d = UserDefaults.standard
                        d.set(components(a), forKey: "os.customWall.a")
                        d.set(components(b), forKey: "os.customWall.b")
                        d.set(components(c), forKey: "os.customWall.c")
                        d.set(style.rawValue, forKey: "os.customWall.style")
                        onDone(true)
                        dismiss()
                    }
                }
            }
        }
    }

    private func components(_ color: Color) -> [Double] {
        var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0, al: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &bl, alpha: &al)
        return [Double(max(0, min(1, r))), Double(max(0, min(1, g))), Double(max(0, min(1, bl)))]
    }
}
