import SwiftUI

/// The wallpaper behind the lock screen, with the dimming and blur picked
/// for it.
@available(iOS 26.0, *)
struct KLockWallpaper: View {
    let index: Int
    @AppStorage(KLockLook.dimKey) private var dim = 0.0
    @AppStorage(KLockLook.blurKey) private var blur = 0.0

    var body: some View {
        WallpaperView(index: index, allowsMotion: true)
            .blur(radius: blur * 30, opaque: true)
            .overlay { Color.black.opacity(dim) }
            .ignoresSafeArea()
    }
}
