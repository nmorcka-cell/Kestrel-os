import SwiftUI

/// A wallpaper that moves slowly. It redraws 30 times a second, which slow
/// motion doesn't need more than, so the display's full rate stays free for
/// scrolling and springs. It rests with Reduce Motion or Low Power Mode on.
@available(iOS 26.0, *)
struct KLiveWallpaper: View {
    let wall: Wallpaper
    var speed = 1.0
    var isPaused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var battery = KBattery.shared

    var body: some View {
        let rests = isPaused || reduceMotion || battery.lowPower || scenePhase != .active
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: rests)) { context in
            // Kept small, so sines stay exact however long the device is up.
            let seconds = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 86_400)
            KWallpaperArt(wall: wall, time: rests ? 0 : seconds * speed)
        }
    }
}

/// The live wallpaper over the Home Screen's still one, while Kestrel OS's
/// wallpaper is used on the Home Screen and moves.
struct KestrelHomeLiveWallpaper: View {
    let isPlaying: Bool

    var body: some View {
        if #available(iOS 26.0, *), KestrelHomeApps.isEnabled {
            KHomeLiveWallpaper(isPlaying: isPlaying)
        }
    }
}

@available(iOS 26.0, *)
private struct KHomeLiveWallpaper: View {
    let isPlaying: Bool

    @AppStorage(SettingsKey.wallpaper) private var wallpaper = 0
    @AppStorage(KTheme.animatedKey) private var isAnimated = false
    @AppStorage(KTheme.speedKey) private var speed = 1.0
    @AppStorage(KTheme.wallKey) private var wallData = Data()
    @AppStorage("os.wallpaperFollowsHome") private var followsHome = true

    var body: some View {
        if isAnimated && followsHome && wallpaper != -1 {
            KLiveWallpaper(wall: Theme.wallpaper(wallpaper), speed: speed, isPaused: !isPlaying)
                .id(wallData)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
