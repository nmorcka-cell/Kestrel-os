import SwiftUI

/// One control placed in Control Center.
@available(iOS 26.0, *)
struct KControlTile: Codable, Identifiable, Equatable {
    var id = UUID()
    var control: KControl
    var size: KTileSize

    init(_ control: KControl, _ size: KTileSize? = nil) {
        self.control = control
        self.size = size ?? control.sizes[0]
    }
}

/// One page of Control Center.
@available(iOS 26.0, *)
struct KControlPage: Codable, Identifiable, Equatable {
    var id = UUID()
    var symbol: String
    var tiles: [KControlTile]
}

/// Control Center's pages, as the person arranged them.
@available(iOS 26.0, *)
@MainActor
final class KControlCenterStore: ObservableObject {
    static let shared = KControlCenterStore()
    static let maxPages = 5

    private static let key = "os.controlCenterPages"
    /// The list of buttons Control Center had before 4.8.
    private static let oldKey = "os.controlCenter"

    @Published var pages: [KControlPage] {
        didSet {
            guard oldValue != pages, let data = try? JSONEncoder().encode(pages) else { return }
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([KControlPage].self, from: data), !saved.isEmpty {
            pages = saved
        } else {
            pages = Self.standard
        }
    }

    /// The usual pages, with the buttons picked before 4.8 kept.
    private static var standard: [KControlPage] {
        let old: [KControl]? = UserDefaults.standard.string(forKey: oldKey)?
            .split(separator: ",")
            .compactMap { KControl(rawValue: String($0)) }
        let buttons: [KControl] = old ?? [.darkMode, .flashlight, .timer, .calculator, .camera, .quickNote, .quickReminder, .lock, .exitButton]
        var main: [KControlTile] = [
            KControlTile(.connectivity), KControlTile(.nowPlaying), KControlTile(.brightness),
            KControlTile(.volume), KControlTile(.focus), KControlTile(.themes, .wide)
        ]
        for button in buttons { main.append(KControlTile(button)) }
        let music: [KControlTile] = [
            KControlTile(.nowPlaying, .full), KControlTile(.volume), KControlTile(.brightness),
            KControlTile(.music, .wide), KControlTile(.liveWallpaper, .wide)
        ]
        return [KControlPage(symbol: "switch.2", tiles: main), KControlPage(symbol: "music.note", tiles: music)]
    }

    func reset() {
        UserDefaults.standard.removeObject(forKey: Self.oldKey)
        withAnimation(.snappy) { pages = Self.standard }
    }

    func add(_ control: KControl, to page: UUID) {
        guard let index = pages.firstIndex(where: { $0.id == page }) else { return }
        withAnimation(.snappy) { pages[index].tiles.append(KControlTile(control)) }
    }

    func remove(_ tile: UUID) {
        withAnimation(.snappy) {
            for index in pages.indices { pages[index].tiles.removeAll { $0.id == tile } }
        }
    }

    /// Gives a control its next size.
    func resize(_ tile: UUID) {
        for page in pages.indices {
            guard let index = pages[page].tiles.firstIndex(where: { $0.id == tile }) else { continue }
            let sizes = pages[page].tiles[index].control.sizes
            let now = sizes.firstIndex(of: pages[page].tiles[index].size) ?? 0
            withAnimation(.snappy) { pages[page].tiles[index].size = sizes[(now + 1) % sizes.count] }
        }
    }

    /// Moves a control to where another one is, on the same page or another.
    func move(_ tile: UUID, onto target: UUID) {
        guard tile != target,
              let from = place(of: tile), let to = place(of: target) else { return }
        withAnimation(.snappy) {
            let moved = pages[from.page].tiles.remove(at: from.index)
            let index = min(to.index, pages[to.page].tiles.count)
            pages[to.page].tiles.insert(moved, at: index)
        }
    }

    func addPage() {
        guard pages.count < Self.maxPages else { return }
        withAnimation(.snappy) { pages.append(KControlPage(symbol: "star.fill", tiles: [])) }
    }

    func removePage(_ id: UUID) {
        guard pages.count > 1 else { return }
        withAnimation(.snappy) { pages.removeAll { $0.id == id } }
    }

    private func place(of tile: UUID) -> (page: Int, index: Int)? {
        for page in pages.indices {
            if let index = pages[page].tiles.firstIndex(where: { $0.id == tile }) { return (page, index) }
        }
        return nil
    }
}
