import SwiftUI

/// Kestrel OS's layer over the Home Screen: boot, lock screen, windows, the
/// menu bar, banners, Control Center, Notification Center, Spotlight and
/// Exposé. Where it shows nothing, touches reach the Home Screen below.
@available(iOS 26.0, *)
struct OSRootView: View {
    @ObservedObject private var os = OSState.shared
    @ObservedObject private var bridge = KestrelBridge.shared
    @ObservedObject private var notes = KNotificationStore.shared
    // Read so a new accent color shows everywhere at once.
    @ObservedObject private var colors = KPaletteStore.shared
    @AppStorage(SettingsKey.wallpaper) private var wallpaper = 0
    @AppStorage(SettingsKey.appearance) private var appearance = 0
    @AppStorage(SettingsKey.accent) private var accent = 0
    @AppStorage(SettingsKey.textSize) private var textSize = 2
    @AppStorage(SettingsKey.boldText) private var boldText = false
    @AppStorage(SettingsKey.menuBar) private var menuBarOn = true
    @AppStorage(KestrelIslandView.enabledKey) private var islandOn = true
    @AppStorage("os.lockAtLaunch") private var lockAtLaunch = true
    @AppStorage("os.lockAfter") private var lockAfter = -1
    @Environment(\.scenePhase) private var scenePhase
    @State private var leftAt: Date?
    @State private var didBoot = false

    private var showsMenuBar: Bool {
        menuBarOn && os.usesWindows && !os.visibleWindows.isEmpty && !os.isLocked
    }

    /// The island steps aside for anything that covers the whole screen.
    private var showsIsland: Bool {
        islandOn && !os.isBooting && !os.isLocked && !os.showControlCenter
            && !os.showNotificationCenter && !os.showExpose && !os.showSearch && !os.showAppLibrary
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Measures the screen without catching touches.
            Color.clear
                .allowsHitTesting(false)
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .global)
                } action: { frame in
                    os.screenFrame = frame
                    os.desktopFrame = CGRect(x: 8, y: 38, width: max(200, frame.width - 16), height: max(200, frame.height - 60))
                }
                .onGeometryChange(for: Double.self) { proxy in
                    proxy.safeAreaInsets.top
                } action: { top in
                    os.safeTop = top
                }

            if !os.isLocked && !os.isBooting {
                if os.showExpose {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .dark)
                        .ignoresSafeArea()
                        .transition(.opacity)
                        .zIndex(0.5)
                }
                KWindowLayer()
                    .zIndex(1)

                if os.usesWindows && !os.showExpose {
                    HStack {
                        Spacer()
                        KMinimizedShelf()
                    }
                    .frame(maxHeight: .infinity)
                    .padding(.trailing, 6)
                    .zIndex(2)
                }

                if showsMenuBar {
                    KMenuBar()
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .zIndex(3)
                }

                if !os.showControlCenter && !os.showNotificationCenter && !os.showExpose && !os.showAppLibrary {
                    edgePulls.zIndex(4)
                    libraryPull.zIndex(4)
                }
                if os.showAppLibrary {
                    KAppLibraryView()
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                        .zIndex(5.5)
                }

                if os.showExpose {
                    KExposeView().transition(.opacity).zIndex(5)
                }
                if os.showSearch {
                    KSpotlightView()
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                        .zIndex(6)
                }
                if os.showNotificationCenter {
                    KNotificationCenterView()
                        .transition(.move(edge: .top))
                        .zIndex(7)
                }
                if os.showControlCenter {
                    ControlCenterView()
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.85, anchor: .topTrailing).combined(with: .opacity),
                            removal: .scale(scale: 0.9, anchor: .topTrailing).combined(with: .opacity)))
                        .zIndex(8)
                }
            }

            if os.isLocked && !os.isBooting {
                ZStack {
                    KLockWallpaper(index: wallpaper)
                    LockScreen()
                    if os.askingPasscode {
                        KPasscodePad()
                            .transition(.opacity)
                    }
                }
                .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .top).combined(with: .opacity)))
                .zIndex(9)
            }

            if showsIsland {
                KestrelIslandView()
                    .transition(.opacity)
                    .zIndex(8.5)
            }

            if os.isBooting {
                BootView()
                    .transition(.opacity)
                    .zIndex(10)
            }

            // The island shows new notifications itself while it is there.
            if let banner = notes.banner, !os.isBooting, !showsIsland {
                KBannerView(note: banner)
                    .padding(.top, showsMenuBar ? 36 : 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(11)
            }
        }
        .environmentObject(os)
        .tint(Theme.accent(accent))
        .preferredColorScheme(Theme.colorScheme(appearance))
        .dynamicTypeSize(KTextSize.size(textSize))
        .fontWeight(boldText ? .semibold : nil)
        .onChange(of: covers, initial: true) { _, covering in
            bridge.showContainer = !covering
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                leftAt = Date()
                // Locked before iPadOS takes the picture for its app switcher.
                if lockAfter == 0, KPasscode.isSet, !os.isLocked { os.lock() }
            case .active:
                if let leftAt, lockAfter > 0, KPasscode.isSet, !os.isLocked,
                   Date().timeIntervalSince(leftAt) >= Double(lockAfter) { os.lock() }
                leftAt = nil
            case .inactive: break
            @unknown default: break
            }
        }
        .onAppear {
            guard !didBoot else { return }
            didBoot = true
            _ = SystemClock.launchDate
            _ = KBattery.shared
            if lockAtLaunch || KPasscode.isSet {
                os.boot()
            } else {
                os.isBooting = false
                os.isLocked = false
            }
        }
    }

    /// Whether Kestrel OS covers the Home Screen right now.
    private var covers: Bool {
        os.isLocked || os.isBooting || (!os.usesWindows && os.frontWindow != nil)
    }

    /// Swipe down from the top left corner for Notification Center and from
    /// the top right corner for Control Center.
    private var edgePulls: some View {
        HStack(spacing: 0) {
            pullZone(width: 160, label: "Open Notification Center") { os.toggleNotificationCenter(true) }
            Spacer()
            pullZone(width: 160, label: "Open Control Center") { os.toggleControlCenter(true) }
        }
        .frame(height: 26)
    }

    /// Swipe in from the right edge for the App Library, from the Home Screen.
    @ViewBuilder private var libraryPull: some View {
        if os.visibleWindows.isEmpty {
            Color.clear
                .frame(width: 16)
                .frame(maxHeight: 420)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 12)
                        .onEnded { value in
                            if value.translation.width < -50 { os.toggleAppLibrary(true) }
                        }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .accessibilityLabel("Open App Library")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { os.toggleAppLibrary(true) }
        }
    }

    private func pullZone(width: CGFloat, label: String, action: @escaping () -> Void) -> some View {
        Color.clear
            .frame(width: width, height: 26)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 10)
                    .onEnded { value in
                        if value.translation.height > 30 { action() }
                    }
            )
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

/// Text size steps for Settings > Display & Brightness.
@available(iOS 26.0, *)
enum KTextSize {
    static let names = ["Extra Small", "Small", "Default", "Large", "Extra Large", "Huge"]

    static func size(_ step: Int) -> DynamicTypeSize {
        switch step {
        case 0: return .xSmall
        case 1: return .small
        case 3: return .xLarge
        case 4: return .xxLarge
        case 5: return .xxxLarge
        default: return .large
        }
    }
}

@available(iOS 26.0, *)
struct BootView: View {
    @State private var progress: CGFloat = 0
    @State private var glow = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 28) {
                KestrelLogo(size: 110)
                    .shadow(color: .cyan.opacity(glow ? 0.8 : 0.2), radius: glow ? 30 : 8)
                Text("Kestrel OS")
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.15))
                    Capsule().fill(.white).frame(width: 180 * progress)
                }
                .frame(width: 180, height: 5)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                glow = true
            }
            withAnimation(.easeInOut(duration: 2.0)) {
                progress = 1
            }
        }
    }
}

@available(iOS 26.0, *)
struct KestrelLogo: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [Color(red: 0.16, green: 0.12, blue: 0.43), Color(red: 0.08, green: 0.66, blue: 0.75)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle()
                .stroke(.white, lineWidth: size * 0.05)
                .padding(size * 0.12)
            Image(systemName: "bird.fill")
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}
