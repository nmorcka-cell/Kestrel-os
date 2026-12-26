import SwiftUI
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
    @State private var pick: PhotosPickerItem?

    var body: some View {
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
            PhotosPicker(selection: $pick, matching: .images) {
                VStack(spacing: 6) {
                    ZStack {
                        if wallpaper < 0 {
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
                            .stroke(wallpaper < 0 ? Theme.accent(accent) : Color.clear, lineWidth: 3)
                    )
                    Text("Photo").font(.caption).foregroundStyle(.primary)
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
                }
                pick = nil
            }
        }
        Toggle("Move with the device (parallax)", isOn: $parallax)
    }
}
