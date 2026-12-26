//  Modified for Kestrel OS on 2026-12-26 (Kestrel OS items on the Home Screen).
import SwiftUI
import PhotosUI
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins

@available(iOS 26.0, *)
struct KPhoto: Identifiable, Codable, Equatable, Hashable {
    var id = UUID()
    var file: String
    var date = Date()
    var favorite = false
    var album: String?

    var url: URL { KPhotoLibrary.folder.appendingPathComponent(file) }
    var isVideo: Bool { KFileKind.isMovie(url) }
}

/// Kestrel's photo library: pictures and videos from Camera, imports and
/// Image Studio, kept in Documents/Kestrel/Photos.
@available(iOS 26.0, *)
@MainActor
final class KPhotoLibrary: ObservableObject {
    static let shared = KPhotoLibrary()
    nonisolated static var folder: URL { KStore.folder("Photos") }

    @Published var items: [KPhoto] = []
    @Published var albums: [String] = []
    private var thumbs: [String: UIImage] = [:]

    private init() {
        items = KStore.load([KPhoto].self, from: "photos.json") ?? []
        albums = KStore.load([String].self, from: "photo-albums.json") ?? []
    }

    func save() {
        items.sort { $0.date > $1.date }
        KStore.save(items, to: "photos.json")
        KStore.save(albums, to: "photo-albums.json")
    }

    @discardableResult
    func add(data: Data, ext: String) -> KPhoto? {
        let url = KStore.uniqueURL(in: Self.folder, name: "IMG_\(Int(Date().timeIntervalSince1970)).\(ext)")
        guard (try? data.write(to: url)) != nil else { return nil }
        let photo = KPhoto(file: url.lastPathComponent)
        items.insert(photo, at: 0)
        save()
        return photo
    }

    func addFile(movedFrom source: URL) {
        let url = KStore.uniqueURL(in: Self.folder, name: source.lastPathComponent)
        try? FileManager.default.moveItem(at: source, to: url)
        items.insert(KPhoto(file: url.lastPathComponent), at: 0)
        save()
    }

    func importFile(_ source: URL) {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let url = KStore.uniqueURL(in: Self.folder, name: source.lastPathComponent)
        try? FileManager.default.copyItem(at: source, to: url)
        items.insert(KPhoto(file: url.lastPathComponent), at: 0)
        save()
    }

    func delete(_ photo: KPhoto) {
        try? FileManager.default.removeItem(at: photo.url)
        items.removeAll { $0.id == photo.id }
        save()
    }

    func toggleFavorite(_ photo: KPhoto) {
        guard let i = items.firstIndex(of: photo) else { return }
        items[i].favorite.toggle()
        save()
    }

    func setAlbum(_ photo: KPhoto, _ album: String?) {
        guard let i = items.firstIndex(of: photo) else { return }
        items[i].album = album
        save()
    }

    func thumbnail(for photo: KPhoto, size: CGFloat) -> UIImage? {
        let key = "\(photo.file)-\(Int(size))"
        if let cached = thumbs[key] { return cached }
        var image: UIImage?
        if photo.isVideo {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: photo.url))
            generator.appliesPreferredTrackTransform = true
            if let cg = try? generator.copyCGImage(at: .zero, actualTime: nil) { image = UIImage(cgImage: cg) }
        } else {
            image = UIImage(contentsOfFile: photo.url.path)
        }
        let thumb = image?.preparingThumbnail(of: CGSize(width: size, height: size))
        thumbs[key] = thumb
        return thumb
    }
}

@available(iOS 26.0, *)
struct KPhotosApp: View {
    @ObservedObject private var library = KPhotoLibrary.shared
    @State private var tab = 0
    @State private var picks: [PhotosPickerItem] = []
    @AppStorage("app.photos.columns") private var columns = 4
    @State private var viewing: KPhoto?
    @State private var newAlbum = ""
    @State private var askingAlbum = false

    var body: some View {
        NavigationStack {
            Group {
                if tab == 0 {
                    grid(library.items)
                } else {
                    collections
                }
            }
            .navigationTitle(tab == 0 ? "Library" : "Collections")
            .kPage()
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("View", selection: $tab) {
                        Text("Library").tag(0)
                        Text("Collections").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 240)
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Menu("Tile Size", systemImage: "square.grid.3x3") {
                        Picker("Tiles", selection: $columns) {
                            Text("Large").tag(2)
                            Text("Medium").tag(4)
                            Text("Small").tag(6)
                            Text("Tiny").tag(9)
                        }
                    }
                    PhotosPicker(selection: $picks, maxSelectionCount: 50, matching: .any(of: [.images, .videos])) {
                        Image(systemName: "plus")
                    }
                }
            }
            .onChange(of: picks) { _, items in
                guard !items.isEmpty else { return }
                Task {
                    for item in items {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            let isVideo = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
                            library.add(data: data, ext: isVideo ? "mov" : "jpg")
                        }
                    }
                    picks = []
                }
            }
            .fullScreenCover(item: $viewing) { photo in
                KPhotoViewer(photo: photo, all: library.items)
            }
            .alert("New Album", isPresented: $askingAlbum) {
                TextField("Name", text: $newAlbum)
                Button("Create") {
                    if !newAlbum.isEmpty, !library.albums.contains(newAlbum) { library.albums.append(newAlbum); library.save() }
                    newAlbum = ""
                }
                Button("Cancel", role: .cancel) { newAlbum = "" }
            }
        }
    }

    private func grid(_ photos: [KPhoto]) -> some View {
        ScrollView {
            if photos.isEmpty {
                ContentUnavailableView("No Photos", systemImage: "photo.on.rectangle", description: Text("Take photos with Camera, or tap + to bring some in."))
                    .padding(.top, 80)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: columns), spacing: 2) {
                ForEach(photos) { photo in
                    Button { viewing = photo } label: {
                        Color.secondary.opacity(0.15)
                            .aspectRatio(1, contentMode: .fill)
                            .overlay {
                                if let image = library.thumbnail(for: photo, size: 400) {
                                    Image(uiImage: image).resizable().scaledToFill()
                                }
                            }
                            .clipped()
                            .overlay(alignment: .bottomLeading) {
                                HStack(spacing: 4) {
                                    if photo.isVideo { Image(systemName: "video.fill") }
                                    if photo.favorite { Image(systemName: "heart.fill") }
                                }
                                .font(.caption)
                                .foregroundStyle(.white)
                                .shadow(radius: 2)
                                .padding(5)
                            }
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(photo.favorite ? "Unfavorite" : "Favorite", systemImage: "heart") { library.toggleFavorite(photo) }
                        Menu("Add to Album", systemImage: "rectangle.stack.badge.plus") {
                            ForEach(library.albums, id: \.self) { album in
                                Button(album) { library.setAlbum(photo, album) }
                            }
                        }
                        Button("Delete", systemImage: "trash", role: .destructive) { library.delete(photo) }
                    }
                }
            }
        }
    }

    private var collections: some View {
        List {
            Section("Pinned") {
                NavigationLink { grid(library.items.filter { $0.favorite }).navigationTitle("Favorites").kPage() } label: {
                    Label("Favorites", systemImage: "heart.fill")
                }
                NavigationLink { grid(library.items.filter { $0.isVideo }).navigationTitle("Videos").kPage() } label: {
                    Label("Videos", systemImage: "video.fill")
                }
                NavigationLink { grid(library.items.filter { Date().timeIntervalSince($0.date) < 30 * 86400 }).navigationTitle("Recent Days").kPage() } label: {
                    Label("Recent Days", systemImage: "calendar")
                }
            }
            Section {
                ForEach(library.albums, id: \.self) { album in
                    NavigationLink { grid(library.items.filter { $0.album == album }).navigationTitle(album).kPage() } label: {
                        Label(album, systemImage: "rectangle.stack")
                    }
                }
                Button("New Album", systemImage: "plus") { askingAlbum = true }
            } header: {
                Text("Albums")
            }
            Section("Memories") {
                let byMonth = Dictionary(grouping: library.items) { $0.date.formatted(.dateTime.month(.wide).year()) }
                ForEach(byMonth.keys.sorted(), id: \.self) { month in
                    NavigationLink { grid(byMonth[month] ?? []).navigationTitle(month).kPage() } label: {
                        Label("\(month) · \(byMonth[month]?.count ?? 0)", systemImage: "sparkles.rectangle.stack")
                    }
                }
            }
        }
    }
}

/// One photo or video, full screen, with zoom, edits and sharing.
@available(iOS 26.0, *)
struct KPhotoViewer: View {
    @State var photo: KPhoto
    let all: [KPhoto]
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var library = KPhotoLibrary.shared
    @State private var scale: CGFloat = 1
    @State private var filter = 0
    @State private var rotation = 0.0
    @State private var depth = false
    @ObservedObject private var motion = KMotion.shared

    private let filters = ["Original", "Vivid", "Mono", "Noir", "Warm", "Cool", "Fade"]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if photo.isVideo {
                VideoPlayer(player: AVPlayer(url: photo.url))
            } else if let image = UIImage(contentsOfFile: photo.url.path) {
                Image(uiImage: Self.apply(filters[filter], to: image))
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(rotation))
                    .scaleEffect(scale)
                    .rotation3DEffect(.degrees(depth ? (motion.x - 0.5) * 16 : 0), axis: (x: 0, y: 1, z: 0))
                    .rotation3DEffect(.degrees(depth ? (motion.y - 0.5) * -16 : 0), axis: (x: 1, y: 0, z: 0))
                    .gesture(MagnifyGesture().onChanged { scale = max(1, $0.magnification) }.onEnded { _ in withAnimation { scale = 1 } })
            }
        }
        .safeAreaInset(edge: .top) {
            HStack {
                Button("Done") { dismiss() }.buttonStyle(.glass)
                Spacer()
                Text(photo.date, format: .dateTime.month().day().year().hour().minute())
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                Spacer()
                Button { library.toggleFavorite(photo); photo.favorite.toggle() } label: {
                    Image(systemName: photo.favorite ? "heart.fill" : "heart")
                }
                .buttonStyle(.glass)
            }
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if !photo.isVideo {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(filters.indices, id: \.self) { i in
                                Button(filters[i]) { filter = i }
                                    .buttonStyle(.glass)
                                    .tint(filter == i ? .yellow : nil)
                            }
                        }
                    }
                }
                HStack(spacing: 14) {
                    ShareLink(item: photo.url) { Image(systemName: "square.and.arrow.up") }.buttonStyle(.glass)
                    if !photo.isVideo {
                        Button { withAnimation { rotation -= 90 } } label: { Image(systemName: "rotate.left") }.buttonStyle(.glass)
                        Button { depth.toggle(); if depth { motion.start() } } label: { Image(systemName: "cube.transparent") }
                            .buttonStyle(.glass)
                            .tint(depth ? .yellow : nil)
                            .accessibilityLabel("Depth effect")
                        Button("Save Edit") { saveEdit() }.buttonStyle(.glass)
                        Button("Wallpaper") {
                            if let data = try? Data(contentsOf: photo.url) { KWallpaperPhoto.set(data) }
                        }
                        .buttonStyle(.glass)
                    }
                    Spacer()
                    Button(role: .destructive) { library.delete(photo); dismiss() } label: { Image(systemName: "trash") }
                        .buttonStyle(.glass)
                }
            }
            .padding()
        }
        .environment(\.colorScheme, .dark)
    }

    private func saveEdit() {
        guard let image = UIImage(contentsOfFile: photo.url.path) else { return }
        var edited = Self.apply(filters[filter], to: image)
        if rotation.truncatingRemainder(dividingBy: 360) != 0 {
            let renderer = UIGraphicsImageRenderer(size: abs(Int(rotation / 90)) % 2 == 1 ? CGSize(width: edited.size.height, height: edited.size.width) : edited.size)
            let source = edited
            edited = renderer.image { ctx in
                ctx.cgContext.translateBy(x: renderer.format.bounds.width / 2, y: renderer.format.bounds.height / 2)
                ctx.cgContext.rotate(by: CGFloat(rotation * .pi / 180))
                source.draw(in: CGRect(x: -source.size.width / 2, y: -source.size.height / 2, width: source.size.width, height: source.size.height))
            }
        }
        if let data = edited.jpegData(compressionQuality: 0.92) {
            library.add(data: data, ext: "jpg")
        }
    }

    static func apply(_ name: String, to image: UIImage) -> UIImage {
        guard name != "Original", let input = CIImage(image: image) else { return image }
        let output: CIImage?
        switch name {
        case "Mono":
            let f = CIFilter.photoEffectMono(); f.inputImage = input; output = f.outputImage
        case "Noir":
            let f = CIFilter.photoEffectNoir(); f.inputImage = input; output = f.outputImage
        case "Fade":
            let f = CIFilter.photoEffectFade(); f.inputImage = input; output = f.outputImage
        case "Vivid":
            let f = CIFilter.colorControls(); f.inputImage = input; f.saturation = 1.5; f.contrast = 1.1; output = f.outputImage
        case "Warm":
            let f = CIFilter.temperatureAndTint(); f.inputImage = input; f.neutral = CIVector(x: 5200, y: 0); f.targetNeutral = CIVector(x: 6500, y: 0); output = f.outputImage
        case "Cool":
            let f = CIFilter.temperatureAndTint(); f.inputImage = input; f.neutral = CIVector(x: 7500, y: 0); f.targetNeutral = CIVector(x: 6500, y: 0); output = f.outputImage
        default:
            output = input
        }
        guard let output, let cg = CIContext().createCGImage(output, from: output.extent) else { return image }
        return UIImage(cgImage: cg, scale: image.scale, orientation: image.imageOrientation)
    }
}
