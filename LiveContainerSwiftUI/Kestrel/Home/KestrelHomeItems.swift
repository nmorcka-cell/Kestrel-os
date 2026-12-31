// Modified for Kestrel OS V2 on 2026-12-31.
//
//  KestrelHomeItems.swift
//  Kestrel OS
//
//  The views and actions zContainer's Home Screen uses for Kestrel OS's own
//  icons and widgets. Not marked for iOS 26 themselves: each one draws the
//  Kestrel view on iOS 26 and a plain placeholder anywhere else.
//

import SwiftUI

extension HomeItem {
    /// An app's icon or a Kestrel app's icon, the items folders can hold.
    var isAppOrKestrel: Bool {
        switch self {
        case .app, .kestrel: return true
        default: return false
        }
    }
}

extension KestrelHomeApps {
    /// Opens a Kestrel app in a Kestrel OS window over the Home Screen.
    @MainActor
    static func open(_ id: String, newWindow: Bool = false) {
        guard #available(iOS 26.0, *) else { return }
        if let app = AppID(rawValue: id) {
            KestrelBridge.shared.openKestrelApp(app, payload: nil, newWindow: newWindow)
        } else if let pin = KWebPin.get(id), let url = KWebPin.normalize(pin.address) {
            KestrelBridge.shared.openKestrelApp(.browser, payload: url, newWindow: newWindow)
        }
    }

    /// Opens the app a Kestrel widget belongs to.
    @MainActor
    static func openWidget(_ id: String) {
        guard let kind = widgetKind(id) else { return }
        let app: String
        switch kind {
        case "clock", "worldclock": app = "clock"
        case "calendar": app = "calendar"
        case "weather": app = "weather"
        case "battery", "screentime": app = "settings"
        case "music": app = "music"
        case "reminders": app = "reminders"
        case "notes": app = "notes"
        case "photos": app = "photos"
        case "custom":
            if #available(iOS 26.0, *) { KestrelBridge.shared.editingCustomWidget = KCustomWidgetSheetItem(id: id) }
            return
        default: return
        }
        open(app)
    }

    /// The name under a Kestrel app's icon.
    static func title(_ id: String) -> String {
        if #available(iOS 26.0, *), let app = AppID(rawValue: id) {
            return app.name
        }
        return KWebPin.get(id)?.title ?? id.capitalized
    }

    /// What VoiceOver calls a Kestrel widget.
    static func widgetTitle(_ id: String) -> String {
        let kind = widgetKind(id) ?? "widget"
        switch kind {
        case "worldclock": return "World Clock widget"
        case "screentime": return "Screen Time widget"
        default: return kind.capitalized + " widget"
        }
    }
}

/// A Kestrel app's icon artwork, at any size.
struct KestrelHomeArtwork: View {
    @AppStorage(KWebPin.revisionKey) private var pinRevision = 0
    let id: String
    let size: Double
    let cornerRadius: Double

    var body: some View {
        Group {
            if #available(iOS 26.0, *), let app = AppID(rawValue: id) {
                AppIcon(app: app, size: size)
            } else if #available(iOS 26.0, *), let pin = KWebPin.get(id) {
                WebAppTile(pin: pin, size: size).id(pinRevision)
            } else {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.gray.opacity(0.4))
            }
        }
        .frame(width: size, height: size)
    }
}

/// A Kestrel app's icon on the Home Screen, with its name under it.
struct KestrelHomeIcon: View {
    @AppStorage(KWebPin.revisionKey) private var pinRevision = 0
    let id: String
    let metrics: HomeMetrics
    let showsLabel: Bool
    let zoomSource: HomeZoomSource

    var body: some View {
        VStack(spacing: HomeDesign.labelSpacing) {
            KestrelHomeArtwork(id: id, size: metrics.iconSize, cornerRadius: metrics.iconCornerRadius)
                .modifier(HomeIconPointerLift(cornerRadius: metrics.iconCornerRadius))
                .modifier(zoomSource)
                .overlay(alignment: .topTrailing) {
                    KestrelIconBadge(id: id)
                        .offset(x: 9, y: -9)
                }
            if showsLabel && !UserDefaults.standard.bool(forKey: KStudio.labelsKey) {
                HomeIconLabel(title: KestrelHomeApps.title(id)).id(pinRevision)
            }
        }
    }
}

/// The red badge on a Kestrel app with unread notifications.
struct KestrelIconBadge: View {
    let id: String

    var body: some View {
        if #available(iOS 26.0, *) {
            KestrelIconBadgeContent(id: id)
        }
    }
}

@available(iOS 26.0, *)
private struct KestrelIconBadgeContent: View {
    let id: String
    @ObservedObject private var center = KNotificationStore.shared

    var body: some View {
        let count = center.unread(for: id)
        if count > 0 {
            Text("\(min(count, 99))")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .frame(minWidth: 22, minHeight: 22)
                .background(Capsule().fill(.red))
        }
    }
}

/// The long-press menu of a Kestrel app's icon.
struct KestrelHomeIconMenuItems: View {
    let id: String

    var body: some View {
        Button("Open", systemImage: "arrow.up.forward.app") {
            KestrelHomeApps.open(id)
        }
        if #available(iOS 26.0, *) {
            if AppID(rawValue: id)?.allowsManyWindows != false {
                Button("Open in New Window", systemImage: "macwindow.badge.plus") {
                    KestrelHomeApps.open(id, newWindow: true)
                }
            }
            if id.hasPrefix("web-") {
                Button("Edit Web App", systemImage: "pencil") {
                    KestrelBridge.shared.openKestrelApp(.webApps, payload: id, newWindow: true)
                }
            }
        }
    }
}

/// A Kestrel widget on the Home Screen.
struct KestrelHomeWidget: View {
    let id: String
    let size: CGSize
    let interactive: Bool

    var body: some View {
        if #available(iOS 26.0, *), KestrelHomeApps.widgetKind(id) == "custom" {
            KCustomWidgetView(id: id, wide: KestrelHomeApps.isWideWidget(id), size: size)
                .allowsHitTesting(interactive)
        } else if #available(iOS 26.0, *) {
            KWidgetView(kind: KestrelHomeApps.widgetKind(id) ?? "clock",
                        wide: KestrelHomeApps.isWideWidget(id),
                        size: size)
                .allowsHitTesting(interactive)
        } else {
            RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.gray.opacity(0.3))
        }
    }
}

/// Edit mode's menu for adding Kestrel widgets.
struct KestrelAddWidgetMenu: View {
    @Environment(HomeScreenModel.self) private var model

    var body: some View {
        if KestrelHomeApps.isEnabled {
            Section {
                Menu {
                    ForEach(KestrelHomeApps.widgetKinds, id: \.self) { kind in
                        Menu(Self.name(kind)) {
                            Button("Small", systemImage: "square") {
                                model.addKestrelWidget(kind: kind, wide: false)
                            }
                            Button("Wide", systemImage: "rectangle") {
                                model.addKestrelWidget(kind: kind, wide: true)
                            }
                        }
                    }
                } label: {
                    Label("Add Kestrel Widget", systemImage: "widget.small.badge.plus")
                }
                Button("Kestrel Spotlight", systemImage: "magnifyingglass") {
                    model.endEditing()
                    if #available(iOS 26.0, *) { KestrelBridge.shared.showSpotlight() }
                }
            }
        }
    }

    static func name(_ kind: String) -> String {
        switch kind {
        case "worldclock": return "World Clock"
        case "screentime": return "Screen Time"
        case "custom": return "Custom (Make Your Own)"
        default: return kind.capitalized
        }
    }
}

extension HomeScreenModel {
    /// Puts a Kestrel widget on the Home Screen at the first place it fits,
    /// and turns to its page.
    func addKestrelWidget(kind: String, wide: Bool) {
        let widgetID = "k\(kind)-\(wide ? "4x2" : "2x2")-" + UUID().uuidString.lowercased()
        let item = HomeItem.widget(widgetID)
        if #available(iOS 26.0, *), kind == "custom" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                KestrelBridge.shared.editingCustomWidget = KCustomWidgetSheetItem(id: widgetID)
            }
        }
        var updated = layout
        updated.append(item)
        updated.removeEmptyPages()
        withAnimation(HomeDesign.reflow) {
            layout = updated
        }
        if let targetPage = updated.slot(of: item)?.page {
            page = targetPage
        }
        HomeLayoutStorage.save(updated)
    }

    /// Puts a Kestrel app's icon back on the Home Screen.
    func restoreKestrelIcon(_ id: String) {
        KestrelHomeApps.hidden.remove(id)
        let item = HomeItem.kestrel(id)
        guard layout.slot(of: item) == nil else { return }
        var updated = layout
        updated.append(item)
        withAnimation(HomeDesign.reflow) {
            layout = updated
        }
        HomeLayoutStorage.save(updated)
    }
}
