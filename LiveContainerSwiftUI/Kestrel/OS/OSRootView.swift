import SwiftUI

@available(iOS 26.0, *)
struct OSRootView: View {
    @StateObject private var os = OSState()
    @AppStorage(SettingsKey.wallpaper) private var wallpaper = 0
    @AppStorage(SettingsKey.appearance) private var appearance = 0
    @AppStorage(SettingsKey.accent) private var accent = 0
    @State private var didBoot = false
    @ObservedObject private var bridge = KestrelBridge.shared

    var body: some View {
        ZStack {
            WallpaperView(index: wallpaper)
                .ignoresSafeArea()

            if os.isBooting {
                BootView()
                    .transition(.opacity)
                    .zIndex(3)
            } else if os.isLocked {
                LockScreen()
                    .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .top).combined(with: .opacity)))
                    .zIndex(2)
            } else {
                HomeScreen()
                    .transition(.scale(scale: 1.08).combined(with: .opacity))
                    .zIndex(0)

                if let app = os.openApp {
                    AppWindow(app: app)
                        .id(app)
                        .transition(.scale(scale: 0.12, anchor: os.launchAnchor).combined(with: .opacity))
                        .zIndex(1)
                }

                if os.showControlCenter {
                    ControlCenterView()
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.85, anchor: .top).combined(with: .opacity),
                            removal: .scale(scale: 0.9, anchor: .top).combined(with: .opacity)))
                        .zIndex(4)
                } else {
                    // Pull down from the top edge to open Control Center.
                    VStack {
                        Color.clear
                            .frame(height: 34)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 10)
                                    .onEnded { value in
                                        if value.translation.height > 40 {
                                            os.toggleControlCenter(true)
                                        }
                                    }
                            )
                            .accessibilityLabel("Open Control Center")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { os.toggleControlCenter(true) }
                        Spacer()
                    }
                    .zIndex(4)
                }
            }

            // Brightness from Control Center dims the whole screen.
            Color.black
                .opacity((1 - os.brightness) * 0.75)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .zIndex(10)
        }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            os.screenFrame = frame
        }
        .environmentObject(os)
        .tint(Theme.accent(accent))
        .preferredColorScheme(Theme.colorScheme(appearance))
        // While LiveContainer's app manager is in front, give it the normal
        // status bar and system gestures back.
        .statusBarHidden(!bridge.showContainer)
        .persistentSystemOverlays(bridge.showContainer ? .automatic : .hidden)
        .defersSystemGestures(on: bridge.showContainer ? [] : .bottom)
        .onAppear {
            if !didBoot {
                didBoot = true
                _ = SystemClock.launchDate
                os.boot()
            }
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
