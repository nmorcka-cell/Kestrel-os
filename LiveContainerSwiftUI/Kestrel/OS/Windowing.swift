import SwiftUI

@available(iOS 26.0, *)
private struct KWindowIDKey: EnvironmentKey {
    static let defaultValue: UUID? = nil
}

@available(iOS 26.0, *)
private struct KPayloadKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

@available(iOS 26.0, *)
extension EnvironmentValues {
    /// The window an app's view is in.
    var kWindowID: UUID? {
        get { self[KWindowIDKey.self] }
        set { self[KWindowIDKey.self] = newValue }
    }

    /// What the window was opened with, like a file's path.
    var kPayload: String? {
        get { self[KPayloadKey.self] }
        set { self[KPayloadKey.self] = newValue }
    }
}

/// Every Kestrel app window, stacked in order, over the Home Screen.
@available(iOS 26.0, *)
struct KWindowLayer: View {
    @EnvironmentObject private var os: OSState

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(os.windows) { window in
                KWindowView(window: window, isFront: window.id == os.frontWindow?.id)
                    .opacity(window.minimized ? 0 : 1)
                    .scaleEffect(window.minimized ? 0.2 : 1, anchor: .bottom)
                    .allowsHitTesting(!window.minimized && !os.showExpose)
                    .accessibilityHidden(window.minimized)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// One window: a floating, movable, resizable glass-edged window on iPad,
/// or the whole screen when windows are off.
@available(iOS 26.0, *)
struct KWindowView: View {
    let window: KWindow
    let isFront: Bool
    @EnvironmentObject private var os: OSState
    @AppStorage(KestrelIslandView.enabledKey) private var islandOn = true
    @State private var moveOffset: CGSize = .zero
    @State private var resizeDelta: CGSize = .zero
    @State private var homeDrag: CGFloat = 0

    private var floating: Bool { os.usesWindows && !window.fullScreen }

    private var frame: CGRect {
        if !os.usesWindows {
            return os.screenFrame.isEmpty ? CGRect(x: 0, y: 0, width: 1000, height: 800) : CGRect(origin: .zero, size: os.screenFrame.size)
        }
        if window.fullScreen {
            return os.desktopFrame
        }
        var f = window.frame
        f.origin.x += moveOffset.width
        f.origin.y += moveOffset.height
        f.size.width = max(340, f.size.width + resizeDelta.width)
        f.size.height = max(300, f.size.height + resizeDelta.height)
        return f
    }

    var body: some View {
        let f = frame
        Group {
            if floating || os.usesWindows {
                windowed
            } else {
                fullScreen
            }
        }
        .frame(width: f.width, height: f.height)
        .position(x: f.midX, y: f.midY)
        .transition(.scale(scale: 0.12, anchor: os.launchAnchor).combined(with: .opacity))
    }

    // MARK: Floating window

    private var windowed: some View {
        VStack(spacing: 0) {
            titleBar
            content
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: window.fullScreen ? 14 : 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: window.fullScreen ? 14 : 22, style: .continuous)
                .strokeBorder(.white.opacity(isFront ? 0.28 : 0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(isFront ? 0.35 : 0.18), radius: isFront ? 30 : 14, y: isFront ? 14 : 6)
        .overlay {
            // A window behind others takes its first tap to come to the
            // front. The front window has no such layer, so every button,
            // list and field in it gets its touches directly.
            if !isFront {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { os.focusWindow(window.id) }
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if floating { resizeHandle }
        }
    }

    private var titleBar: some View {
        ZStack {
            Text(window.app.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isFront ? .primary : .secondary)
            HStack(spacing: 8) {
                KWindowControls(window: window)
                Spacer()
            }
            .padding(.horizontal, 12)
        }
        .frame(height: 38)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .global)
                .onChanged { value in
                    guard floating else { return }
                    os.focusWindow(window.id)
                    moveOffset = value.translation
                }
                .onEnded { value in
                    guard floating else { return }
                    commitMove(value)
                }
        )
    }

    /// Flick a window to an edge to tile it, up to fill the screen, or down
    /// to minimize it, as on iPadOS 26.
    private func commitMove(_ value: DragGesture.Value) {
        let predicted = value.predictedEndTranslation
        let area = os.desktopFrame
        moveOffset = .zero
        if predicted.height < -500 && abs(predicted.width) < 300 {
            os.toggleFullScreen(window.id)
            return
        }
        if predicted.height > 600 && abs(predicted.width) < 300 {
            os.minimize(window.id)
            return
        }
        if predicted.width < -600 {
            os.tile(window.id, .left)
            return
        }
        if predicted.width > 600 {
            os.tile(window.id, .right)
            return
        }
        var f = window.frame
        f.origin.x += value.translation.width
        f.origin.y += value.translation.height
        // Windows may go partly off screen, but the title bar stays reachable.
        f.origin.y = min(max(f.origin.y, area.minY), area.maxY - 60)
        f.origin.x = min(max(f.origin.x, area.minX - f.width + 120), area.maxX - 120)
        os.setFrame(window.id, f)
    }

    private var resizeHandle: some View {
        Image(systemName: "arrow.down.right.and.arrow.up.left")
            .rotationEffect(.degrees(90))
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .frame(width: 30, height: 30)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        os.focusWindow(window.id)
                        resizeDelta = value.translation
                    }
                    .onEnded { value in
                        var f = window.frame
                        f.size.width = max(340, f.size.width + value.translation.width)
                        f.size.height = max(300, f.size.height + value.translation.height)
                        resizeDelta = .zero
                        os.setFrame(window.id, f, remember: true)
                    }
            )
            .accessibilityLabel("Resize window")
    }

    // MARK: Full screen (windows off)

    private var fullScreen: some View {
        VStack(spacing: 0) {
            HStack {
                Menu {
                    KWindowMenuItems(window: window)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 44, height: 22)
                        .contentShape(Capsule())
                }
                .buttonStyle(.glass)
            }
            // Below the island, which would cover this menu otherwise.
            .padding(.top, islandOn ? KIslandPlace.overhang(safeTop: os.safeTop) + 4 : 4)
            content
            HomeBar()
                .gesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged { value in homeDrag = value.translation.height }
                        .onEnded { value in
                            homeDrag = 0
                            if abs(value.translation.width) > 80 && abs(value.translation.width) > abs(value.translation.height) {
                                os.switchToPrevious()
                            } else if value.translation.height < -140 {
                                os.toggleExpose()
                            } else if value.translation.height < -40 || value.predictedEndTranslation.height < -200 {
                                os.goHome()
                            }
                        }
                )
                .onTapGesture { os.goHome() }
        }
        .background(Color(.systemBackground).ignoresSafeArea())
        .scaleEffect(1 + min(0, homeDrag) / 1400)
    }

    private var content: some View {
        window.app.content
            .modifier(KAppBackdrop(app: window.app))
            .environment(\.kWindowID, window.id)
            .environment(\.kPayload, window.payload)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear { KNotificationStore.shared.markRead(app: window.app.rawValue) }
    }
}

/// The three round window buttons: close, minimize, and full screen, which
/// also holds the tiling menu.
@available(iOS 26.0, *)
struct KWindowControls: View {
    let window: KWindow
    @EnvironmentObject private var os: OSState

    var body: some View {
        HStack(spacing: 8) {
            dot(.red, symbol: "xmark", label: "Close") { os.close(window.id) }
            dot(.yellow, symbol: "minus", label: "Minimize") { os.minimize(window.id) }
            Menu {
                KWindowMenuItems(window: window)
            } label: {
                Circle().fill(Color.green)
                    .frame(width: 14, height: 14)
                    .overlay(Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 7, weight: .black)).foregroundStyle(.black.opacity(0.55)))
                    .frame(width: 26, height: 26)
                    .contentShape(Circle())
            } primaryAction: {
                os.toggleFullScreen(window.id)
            }
            .accessibilityLabel("Full screen and tiling")
        }
    }

    private func dot(_ color: Color, symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle().fill(color)
                .frame(width: 14, height: 14)
                .overlay(Image(systemName: symbol).font(.system(size: 7, weight: .black)).foregroundStyle(.black.opacity(0.55)))
                .frame(width: 26, height: 26)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Window commands, shared by the green button, the menu bar and the
/// full-screen "…" button.
@available(iOS 26.0, *)
struct KWindowMenuItems: View {
    let window: KWindow
    @EnvironmentObject private var os: OSState

    var body: some View {
        Section {
            Button(window.fullScreen ? "Exit Full Screen" : "Full Screen", systemImage: "arrow.up.left.and.arrow.down.right") {
                os.toggleFullScreen(window.id)
            }
            Button("Minimize", systemImage: "minus") { os.minimize(window.id) }
            Button("Close", systemImage: "xmark") { os.close(window.id) }
        }
        if os.usesWindows {
            Section("Move & Resize") {
                ForEach([KTile.left, .right, .top, .bottom, .center], id: \.self) { tile in
                    Button(tile.name, systemImage: tile.symbol) { os.tile(window.id, tile) }
                }
                Menu("Quarters", systemImage: "rectangle.split.2x2") {
                    ForEach([KTile.topLeft, .topRight, .bottomLeft, .bottomRight], id: \.self) { tile in
                        Button(tile.name) { os.tile(window.id, tile) }
                    }
                }
                Menu("Thirds", systemImage: "rectangle.split.3x1") {
                    ForEach([KTile.leftThird, .centerThird, .rightThird], id: \.self) { tile in
                        Button(tile.name) { os.tile(window.id, tile) }
                    }
                }
            }
        }
        Section {
            if window.app.allowsManyWindows {
                Button("New \(window.app.name) Window", systemImage: "macwindow.badge.plus") {
                    os.open(window.app, newWindow: true)
                }
            }
            Button("Show All Windows", systemImage: "rectangle.3.group") { os.toggleExpose() }
        }
    }
}

/// The menu bar along the top while Kestrel windows are open on iPad.
@available(iOS 26.0, *)
struct KMenuBar: View {
    @EnvironmentObject private var os: OSState
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @ObservedObject private var battery = KBattery.shared

    var body: some View {
        HStack(spacing: 18) {
            Menu {
                Button("About Kestrel OS", systemImage: "info.circle") { os.open(.settings, payload: "about") }
                Button("Settings…", systemImage: "gearshape") { os.open(.settings) }
                Divider()
                Button("Spotlight", systemImage: "magnifyingglass") { os.toggleSearch(true) }
                Button("Lock Screen", systemImage: "lock") { os.lock() }
                Button("Restart Kestrel OS", systemImage: "arrow.clockwise") { os.boot() }
            } label: {
                Image(systemName: "bird.fill").font(.system(size: 15, weight: .bold))
            }

            if let front = os.frontWindow {
                Menu {
                    if front.app.allowsManyWindows {
                        Button("New Window", systemImage: "macwindow.badge.plus") { os.open(front.app, newWindow: true) }
                    }
                    Button("Close Window", systemImage: "xmark") { os.close(front.id) }
                    Divider()
                    Button("Quit \(front.app.name)", systemImage: "power") { os.quit(front.app) }
                } label: {
                    Text(front.app.name).font(.subheadline.weight(.bold))
                }

                Menu {
                    KWindowMenuItems(window: front)
                    Divider()
                    Button("Minimize All", systemImage: "rectangle.stack") { os.minimizeAll() }
                } label: {
                    Text("Window").font(.subheadline)
                }
            }

            Menu {
                Button("Home Screen", systemImage: "house") { os.goHome() }
                Button("Notification Center", systemImage: "bell") { os.toggleNotificationCenter(true) }
                Button("Control Center", systemImage: "switch.2") { os.toggleControlCenter(true) }
                Button("Spotlight", systemImage: "magnifyingglass") { os.toggleSearch(true) }
                Divider()
                ForEach(KRecents.shared.apps.prefix(5)) { app in
                    Button(app.name, systemImage: app.symbol) { os.open(app) }
                }
            } label: {
                Text("Go").font(.subheadline)
            }

            Spacer()

            if let focus = os.focus {
                Image(systemName: focus.symbol).foregroundStyle(focus.color)
            }
            Button { os.toggleSearch(true) } label: {
                Image(systemName: "magnifyingglass")
            }
            .accessibilityLabel("Spotlight")
            Button { os.toggleControlCenter(true) } label: {
                Image(systemName: "switch.2")
            }
            .accessibilityLabel("Control Center")
            Image(systemName: battery.symbol)
            TimelineView(.periodic(from: .now, by: 15)) { context in
                Text(context.date, format: .dateTime.weekday(.abbreviated).hour(.defaultDigits(amPM: use24h ? .omitted : .abbreviated)).minute())
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .onTapGesture { os.toggleNotificationCenter(true) }
            }
        }
        .font(.subheadline)
        .foregroundStyle(.primary)
        .padding(.horizontal, 16)
        .frame(height: 30)
        .frame(maxWidth: .infinity)
        .kestrelGlass(Rectangle())
        .buttonStyle(.plain)
    }
}

/// Every window side by side, to pick one (Exposé), with minimized ones too.
@available(iOS 26.0, *)
struct KExposeView: View {
    @EnvironmentObject private var os: OSState

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
                .onTapGesture { os.toggleExpose() }
            VStack(spacing: 18) {
                Text(os.windows.isEmpty ? "No open windows" : "Windows")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 22)], spacing: 22) {
                        ForEach(os.windows.reversed()) { window in
                            card(window)
                        }
                    }
                    .padding(24)
                }
                .frame(maxWidth: 1000)
                if !os.windows.isEmpty {
                    HStack {
                        Button("Minimize All") { os.minimizeAll(); os.toggleExpose() }
                        Button("Close All", role: .destructive) {
                            for window in os.windows { os.close(window.id) }
                            os.toggleExpose()
                        }
                    }
                    .buttonStyle(.glass)
                    .padding(.bottom, 30)
                }
            }
            .padding(.top, 50)
        }
        .environment(\.colorScheme, .dark)
    }

    private func card(_ window: KWindow) -> some View {
        Button {
            os.focusWindow(window.id)
            os.toggleExpose()
        } label: {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(LinearGradient(colors: window.app.colors.map { $0.opacity(0.55) }, startPoint: .topLeading, endPoint: .bottomTrailing))
                    AppIcon(app: window.app, size: 72)
                }
                .frame(height: 150)
                .overlay(alignment: .topTrailing) {
                    Button {
                        os.close(window.id)
                    } label: {
                        Image(systemName: "xmark").font(.caption.bold()).frame(width: 28, height: 28)
                    }
                    .buttonStyle(.glass)
                    .padding(8)
                }
                Text(window.minimized ? "\(window.app.name) (minimized)" : window.app.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(PressableStyle())
    }
}

/// Minimized windows, in a glass strip at the right edge.
@available(iOS 26.0, *)
struct KMinimizedShelf: View {
    @EnvironmentObject private var os: OSState

    var body: some View {
        let minimized = os.minimizedWindows
        if !minimized.isEmpty {
            VStack(spacing: 10) {
                ForEach(minimized) { window in
                    Button {
                        os.focusWindow(window.id)
                    } label: {
                        AppIcon(app: window.app, size: 40)
                    }
                    .buttonStyle(PressableStyle())
                    .contextMenu {
                        Button("Close", systemImage: "xmark") { os.close(window.id) }
                    }
                    .accessibilityLabel("Show \(window.app.name)")
                }
                Button {
                    os.toggleExpose()
                } label: {
                    Image(systemName: "rectangle.3.group").font(.body.weight(.semibold)).frame(width: 40, height: 34)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .accessibilityLabel("Show all windows")
            }
            .padding(8)
            .kestrelGlass(Capsule())
            .environment(\.colorScheme, .dark)
        }
    }
}
