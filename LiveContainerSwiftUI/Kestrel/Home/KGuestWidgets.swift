//
//  KGuestWidgets.swift
//  Kestrel OS
//
//  Widgets that come with apps installed in Kestrel OS. The app draws them
//  while it is open (TweakLoader/KestrelGuestWidgets.m), and this shows the
//  picture that belongs to the time it is.
//
import SwiftUI

/// The widgets an app has drawn, from its folder's widgets.json.
struct KGuestWidgetSet: Identifiable {
    struct Picture: Codable { var date: Double; var file: String }
    struct Widget: Codable, Identifiable {
        var kind: String
        /// Pictures by size, like 2x2.
        var pictures: [String: [Picture]]
        var id: String { kind }
    }
    struct Info: Codable { var made: Double; var widgets: [Widget] }

    /// The app's folder name, and the extension's under it.
    let app: String
    let extensionName: String
    let info: Info
    var id: String { app + "/" + extensionName }
}

enum KGuestWidgets {
    static let switchKey = "KestrelGuestWidgets"
    static let sizes = ["2x2", "4x2", "4x4"]

    static var isOn: Bool {
        get { LCUtils.appGroupUserDefault.bool(forKey: switchKey) }
        set { LCUtils.appGroupUserDefault.set(newValue, forKey: switchKey) }
    }

    static var folder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Kestrel/AppWidgets", isDirectory: true)
    }

    static func all() -> [KGuestWidgetSet] {
        let fm = FileManager.default
        return names(in: folder).flatMap { app in
            names(in: folder.appendingPathComponent(app)).compactMap { part in
                let file = folder.appendingPathComponent(app).appendingPathComponent(part).appendingPathComponent("widgets.json")
                guard fm.fileExists(atPath: file.path), let data = try? Data(contentsOf: file),
                      let info = try? JSONDecoder().decode(KGuestWidgetSet.Info.self, from: data), !info.widgets.isEmpty else { return nil }
                return KGuestWidgetSet(app: app, extensionName: part, info: info)
            }
        }
    }

    private static func names(in folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
    }

    /// Lets apps that were left alone try again.
    static func tryAgain() {
        for app in names(in: folder) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(app).appendingPathComponent("drawing")) }
    }

    // MARK: On the Home Screen
    //
    // A widget's id is a<size>-<uuid>. Which one it is, is kept by that id.

    struct Place: Codable { var app: String; var extensionName: String; var kind: String }
    private static let placesKey = "kestrel.guestWidgets.places"

    static func isWidget(_ id: String) -> Bool { sizes.contains { id.hasPrefix("a\($0)-") } }

    static func span(_ id: String) -> (columns: Int, rows: Int) {
        id.hasPrefix("a4x4-") ? (4, 4) : id.hasPrefix("a4x2-") ? (4, 2) : (2, 2)
    }

    private static var places: [String: Place] {
        get {
            guard let data = UserDefaults.standard.data(forKey: placesKey) else { return [:] }
            return (try? JSONDecoder().decode([String: Place].self, from: data)) ?? [:]
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: placesKey) }
    }

    static func place(_ id: String) -> Place? { places[id] }

    static func newID(for place: Place, size: String) -> String {
        let id = "a\(size)-\(UUID().uuidString.lowercased())"
        places[id] = place
        return id
    }

    static func picture(_ id: String, isDark: Bool, at date: Date) -> UIImage? {
        guard let place = place(id), let size = sizes.first(where: { id.hasPrefix("a\($0)-") }) else { return nil }
        let home = folder.appendingPathComponent(place.app).appendingPathComponent(place.extensionName)
        guard let data = try? Data(contentsOf: home.appendingPathComponent("widgets.json")),
              let info = try? JSONDecoder().decode(KGuestWidgetSet.Info.self, from: data),
              let pictures = info.widgets.first(where: { $0.kind == place.kind })?.pictures[size], !pictures.isEmpty else { return nil }
        let picture = pictures.last { $0.date <= date.timeIntervalSince1970 } ?? pictures[0]
        let name = picture.file as NSString
        let dark = home.appendingPathComponent(name.deletingPathExtension + "-dark.png")
        return (isDark ? UIImage(contentsOfFile: dark.path) : nil) ?? UIImage(contentsOfFile: home.appendingPathComponent(picture.file).path)
    }
}

/// One of them on the Home Screen.
struct KGuestWidgetView: View {
    let id: String
    let size: CGSize
    let cornerRadius: Double

    @Environment(HomeScreenModel.self) private var home
    @Environment(SystemAppearance.self) private var system

    var body: some View {
        TimelineView(.everyMinute) { context in
            Group {
                if let image = KGuestWidgets.picture(id, isDark: system.isDark, at: context.date) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "widget.small").font(.title2)
                        Text(app == nil ? "This app is gone" : "Open \(app?.displayName ?? "") to draw this widget")
                            .font(.caption).multilineTextAlignment(.center)
                    }
                    .foregroundStyle(.secondary)
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background { HomeWidgetBackground() }
                    .environment(\.colorScheme, system.isDark ? .dark : .light)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
        }
    }

    private var app: LCAppModel? { home.guestWidgetApp(id) }
}

extension HomeScreenModel {
    func guestWidgetApp(_ id: String) -> LCAppModel? {
        guard let folder = KGuestWidgets.place(id)?.app else { return nil }
        return apps.values.first { $0.appInfo.relativeBundlePath == folder }
    }

    func addGuestWidget(_ place: KGuestWidgets.Place, size: String) {
        let item = HomeItem.widget(KGuestWidgets.newID(for: place, size: size))
        var updated = layout
        updated.append(item)
        updated.removeEmptyPages()
        withAnimation(HomeDesign.reflow) { layout = updated }
        if let target = updated.slot(of: item)?.page { page = target }
        HomeLayoutStorage.save(updated)
    }
}

/// In edit mode's menu: the widgets apps have drawn.
struct KGuestWidgetMenu: View {
    @Environment(HomeScreenModel.self) private var home

    var body: some View {
        let sets = KGuestWidgets.isOn ? KGuestWidgets.all() : []
        if !sets.isEmpty {
            Menu("Add App's Widget", systemImage: "app.badge") {
                ForEach(sets) { set in
                    let name = home.apps.values.first { $0.appInfo.relativeBundlePath == set.app }?.displayName
                    if let name {
                        Menu(name) {
                            ForEach(set.info.widgets) { widget in
                                Menu(widget.kind) {
                                    ForEach(KGuestWidgets.sizes.filter { !(widget.pictures[$0] ?? []).isEmpty }, id: \.self) { size in
                                        Button(size == "2x2" ? "Small" : size == "4x2" ? "Wide" : "Large") {
                                            home.addGuestWidget(.init(app: set.app, extensionName: set.extensionName, kind: widget.kind), size: size)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// The switch in Settings > Home Screen.
@available(iOS 26.0, *)
struct KGuestWidgetSettings: View {
    @State private var isOn = KGuestWidgets.isOn
    @State private var count = KGuestWidgets.all().count

    var body: some View {
        Section {
            Toggle("Widgets from Your Apps", isOn: $isOn)
                .onChange(of: isOn) { _, new in KGuestWidgets.isOn = new }
            if isOn {
                LabeledContent("Apps with Widgets", value: "\(count)")
                Button("Try All Apps Again") { KGuestWidgets.tryAgain() }
            }
        } header: {
            Text("Widgets from Your Apps (Experimental)")
        } footer: {
            Text("Turn this on, then open an app that has widgets and leave it open for a moment. It draws them for the next 24 hours. Then come back, tap Edit on the Home Screen and choose Add App's Widget. They change only when the app is open, and tapping one opens its app. Not every widget can be drawn. iPadOS doesn't run widgets of apps inside another app, so the app does it itself, and one that closes twice while drawing is left alone.")
        }
    }
}
