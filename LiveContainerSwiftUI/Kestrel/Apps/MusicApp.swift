//  Modified for Kestrel OS on 2026-12-26 (Kestrel OS items on the Home Screen).
import SwiftUI
import AVFoundation
import MediaPlayer
import UniformTypeIdentifiers

/// A song imported into Kestrel Music.
@available(iOS 26.0, *)
struct KTrack: Identifiable, Codable, Equatable, Hashable {
    var id = UUID()
    var file: String
    var title: String
    var artist: String
    var album: String
    var duration: Double
    var pinned = false
    var plays = 0
    var added = Date()

    var url: URL { KMusicPlayer.folder.appendingPathComponent(file) }
}

/// Kestrel's music player: plays songs imported from Files, with a queue,
/// shuffle, repeat, AutoMix-style crossfades and lock screen controls.
@available(iOS 26.0, *)
@MainActor
final class KMusicPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = KMusicPlayer()
    nonisolated static var folder: URL { KStore.folder("Music") }

    @Published private(set) var library: [KTrack] = []
    @Published private(set) var queue: [KTrack] = []
    @Published private(set) var current: KTrack?
    @Published private(set) var isPlaying = false
    @Published var progress: Double = 0
    @Published var shuffle = false
    @Published var repeatOne = false
    @Published var autoMix = UserDefaults.standard.bool(forKey: "app.music.automix") {
        didSet { UserDefaults.standard.set(autoMix, forKey: "app.music.automix") }
    }
    @Published var volume: Double = 0.8 {
        didSet { player?.volume = Float(volume) }
    }

    private var player: AVAudioPlayer?
    private var fadingOut: AVAudioPlayer?
    private var timer: Timer?
    private var index = 0

    private override init() {
        super.init()
        library = KStore.load([KTrack].self, from: "music.json") ?? []
        setUpRemoteControls()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            Task { @MainActor in KMusicPlayer.shared.tick() }
        }
    }

    // MARK: Library

    func importFiles(_ urls: [URL]) async {
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let target = KStore.uniqueURL(in: Self.folder, name: url.lastPathComponent)
            do {
                try FileManager.default.copyItem(at: url, to: target)
            } catch {
                continue
            }
            let asset = AVURLAsset(url: target)
            var title = url.deletingPathExtension().lastPathComponent
            var artist = "Unknown Artist"
            var album = "Unknown Album"
            var duration = 0.0
            if let time = try? await asset.load(.duration) { duration = time.seconds.isFinite ? time.seconds : 0 }
            if let items = try? await asset.load(.commonMetadata) {
                for item in items {
                    guard let key = item.commonKey, let value = try? await item.load(.stringValue) else { continue }
                    switch key {
                    case .commonKeyTitle: title = value
                    case .commonKeyArtist: artist = value
                    case .commonKeyAlbumName: album = value
                    default: break
                    }
                }
            }
            library.append(KTrack(file: target.lastPathComponent, title: title, artist: artist, album: album, duration: duration))
        }
        save()
    }

    func delete(_ track: KTrack) {
        if current?.id == track.id { stop() }
        try? FileManager.default.removeItem(at: track.url)
        library.removeAll { $0.id == track.id }
        queue.removeAll { $0.id == track.id }
        save()
    }

    func togglePin(_ track: KTrack) {
        guard let i = library.firstIndex(of: track) else { return }
        library[i].pinned.toggle()
        save()
    }

    private func save() {
        KStore.save(library, to: "music.json")
    }

    // MARK: Playing

    func play(_ track: KTrack, in list: [KTrack]) {
        queue = shuffle ? [track] + list.filter { $0.id != track.id }.shuffled() : list
        index = queue.firstIndex(of: track) ?? 0
        start(queue[index], crossfade: false)
    }

    func toggle() {
        guard let player else {
            if let first = library.first { play(first, in: library) }
            return
        }
        if player.isPlaying {
            player.pause()
            isPlaying = false
        } else {
            activateSession()
            player.play()
            isPlaying = true
        }
        updateNowPlaying()
    }

    func next() {
        guard !queue.isEmpty else { return }
        index = (index + 1) % queue.count
        start(queue[index], crossfade: false)
    }

    func previous() {
        guard !queue.isEmpty else { return }
        if let player, player.currentTime > 3 {
            player.currentTime = 0
            return
        }
        index = (index - 1 + queue.count) % queue.count
        start(queue[index], crossfade: false)
    }

    func seek(to fraction: Double) {
        guard let player else { return }
        player.currentTime = fraction * player.duration
        progress = fraction
        updateNowPlaying()
    }

    func stop() {
        player?.stop()
        player = nil
        current = nil
        isPlaying = false
        progress = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func activateSession() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func start(_ track: KTrack, crossfade: Bool) {
        activateSession()
        guard let newPlayer = try? AVAudioPlayer(contentsOf: track.url) else { return }
        newPlayer.delegate = self
        if crossfade, let old = player {
            fadingOut = old
            old.setVolume(0, fadeDuration: 6)
            newPlayer.volume = 0
            newPlayer.play()
            newPlayer.setVolume(Float(volume), fadeDuration: 6)
        } else {
            player?.stop()
            newPlayer.volume = Float(volume)
            newPlayer.play()
        }
        player = newPlayer
        current = track
        isPlaying = true
        if let i = library.firstIndex(where: { $0.id == track.id }) {
            library[i].plays += 1
            save()
        }
        updateNowPlaying()
    }

    private func tick() {
        guard let player, player.duration > 0 else { return }
        progress = player.currentTime / player.duration
        // AutoMix: blend into the next song for the last six seconds.
        if autoMix, !repeatOne, isPlaying, queue.count > 1, player.duration - player.currentTime < 6, fadingOut !== player {
            index = (index + 1) % queue.count
            start(queue[index], crossfade: true)
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ finished: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard finished === self.player else { return }
            if self.repeatOne, let current = self.current {
                self.start(current, crossfade: false)
            } else if self.index + 1 < self.queue.count {
                self.next()
            } else {
                self.isPlaying = false
                self.progress = 0
            }
        }
    }

    private func updateNowPlaying() {
        guard let current else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: current.title,
            MPMediaItemPropertyArtist: current.artist,
            MPMediaItemPropertyAlbumTitle: current.album,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let player {
            info[MPMediaItemPropertyPlaybackDuration] = player.duration
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = player.currentTime
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func setUpRemoteControls() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { _ in
            Task { @MainActor in if !KMusicPlayer.shared.isPlaying { KMusicPlayer.shared.toggle() } }
            return .success
        }
        center.pauseCommand.addTarget { _ in
            Task { @MainActor in if KMusicPlayer.shared.isPlaying { KMusicPlayer.shared.toggle() } }
            return .success
        }
        center.nextTrackCommand.addTarget { _ in
            Task { @MainActor in KMusicPlayer.shared.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { _ in
            Task { @MainActor in KMusicPlayer.shared.previous() }
            return .success
        }
    }
}

/// Generated artwork for a song: colors from its title, since imported
/// files rarely carry art we can read quickly.
@available(iOS 26.0, *)
struct KArtwork: View {
    let track: KTrack?
    let size: CGFloat

    /// The cover's two colors, which the big player also uses.
    static func look(of track: KTrack?) -> (seed: Int, colors: [Color]) {
        // Not `hashValue`, which changes each launch and with it every cover.
        let words = track.map { $0.album.isEmpty || $0.album == "Unknown Album" ? $0.title : $0.album } ?? "Kestrel"
        let seed = words.unicodeScalars.reduce(7) { ($0 &* 31 &+ Int($1.value)) & 0xFFFFFF }
        // Steps by the golden ratio, so close names get far apart colors.
        let hue = (Double(seed) * 0.618034).truncatingRemainder(dividingBy: 1)
        return (seed, [Color(hue: hue, saturation: 0.62, brightness: 0.95),
                       Color(hue: (hue + 0.12).truncatingRemainder(dividingBy: 1), saturation: 0.8, brightness: 0.5)])
    }

    var body: some View {
        let (seed, colors) = Self.look(of: track)
        RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
            .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                // Rings from one corner, a little different for each cover.
                ZStack {
                    ForEach(1..<5) { ring in
                        Circle()
                            .strokeBorder(.white.opacity(0.22 - Double(ring) * 0.035), lineWidth: size * 0.05)
                            .frame(width: size * 0.42 * Double(ring), height: size * 0.42 * Double(ring))
                    }
                }
                .offset(x: seed % 2 == 0 ? size * 0.42 : -size * 0.42, y: seed % 3 == 0 ? -size * 0.4 : size * 0.4)
            }
            .overlay(Image(systemName: track == nil ? "music.note" : "music.quarternote.3").font(.system(size: size * 0.34, weight: .medium)).foregroundStyle(.white))
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.18))
            .accessibilityHidden(true)
    }
}

@available(iOS 26.0, *)
struct KMusicApp: View {
    @ObservedObject private var player = KMusicPlayer.shared
    @State private var importing = false
    @State private var search = ""
    @State private var section = 0
    @State private var showsPlayer = false
    @Namespace private var cover

    private var tracks: [KTrack] {
        var list = player.library
        if !search.isEmpty {
            list = list.filter { $0.title.localizedCaseInsensitiveContains(search) || $0.artist.localizedCaseInsensitiveContains(search) }
        }
        switch section {
        case 1: list.sort { $0.plays > $1.plays }
        case 2: list.sort { $0.added > $1.added }
        default: list.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        }
        return list
    }

    var body: some View {
        NavigationStack {
            List {
                let pinned = player.library.filter { $0.pinned }
                if !pinned.isEmpty && search.isEmpty {
                    Section("Pinned") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(pinned) { track in
                                    Button { player.play(track, in: pinned) } label: {
                                        VStack(alignment: .leading) {
                                            KArtwork(track: track, size: 140)
                                            Text(track.title).font(.subheadline.weight(.semibold)).lineLimit(1).frame(width: 140, alignment: .leading)
                                            Text(track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1).frame(width: 140, alignment: .leading)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                Section {
                    Picker("Sort", selection: $section) {
                        Text("Songs").tag(0)
                        Text("Most Played").tag(1)
                        Text("Recently Added").tag(2)
                    }
                    .pickerStyle(.segmented)
                    if player.library.isEmpty {
                        ContentUnavailableView {
                            Label("No Music Yet", systemImage: "music.note")
                        } description: {
                            Text("Import songs from Files (MP3, M4A, WAV, AAC). They play here and on the lock screen.")
                        } actions: {
                            Button("Import Songs") { importing = true }.buttonStyle(.glassProminent)
                        }
                    }
                    ForEach(tracks) { track in
                        Button { player.play(track, in: tracks) } label: {
                            HStack(spacing: 12) {
                                KArtwork(track: track, size: 48)
                                    .overlay {
                                        if player.current?.id == track.id {
                                            KIslandBars(active: player.isPlaying)
                                                .frame(width: 48, height: 48)
                                                .background(.black.opacity(0.55), in: .rect(cornerRadius: 9))
                                        }
                                    }
                                VStack(alignment: .leading) {
                                    Text(track.title).fontWeight(player.current?.id == track.id ? .semibold : .regular).foregroundStyle(player.current?.id == track.id ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                                    Text(track.artist).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if track.pinned { Image(systemName: "pin.fill").foregroundStyle(.orange) }
                                Text(Duration.seconds(track.duration).formatted(.time(pattern: .minuteSecond))).font(.caption).foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(track.pinned ? "Unpin" : "Pin to Top", systemImage: "pin") { player.togglePin(track) }
                            Button("Delete", systemImage: "trash", role: .destructive) { player.delete(track) }
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { player.delete(track) }
                            Button("Pin") { player.togglePin(track) }.tint(.orange)
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Songs and artists")
            .navigationTitle("Music")
            .kPage()
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Import", systemImage: "plus") { importing = true }
                }
                ToolbarItem(placement: .secondaryAction) {
                    Toggle("AutoMix", isOn: $player.autoMix)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if player.current != nil { miniPlayer }
            }
            .sheet(isPresented: $showsPlayer) {
                KNowPlaying()
                    .navigationTransition(.zoom(sourceID: "cover", in: cover))
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.audio, .mp3, .mpeg4Audio, .wav], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result {
                    Task { await player.importFiles(urls) }
                }
            }
        }
    }

    private var miniPlayer: some View {
        HStack(spacing: 4) {
            Button { showsPlayer = true } label: {
                HStack(spacing: 12) {
                    KArtwork(track: player.current, size: 44)
                        .matchedTransitionSource(id: "cover", in: cover)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(player.current?.title ?? "").font(.subheadline.weight(.semibold))
                        Text(player.current?.artist ?? "").font(.caption).foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .accessibilityHint("Opens the player")
            Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill") { player.toggle() }
                .contentTransition(.symbolEffect(.replace))
                .font(.title2)
                .frame(width: 48, height: 48)
                .contentShape(.circle)
            Button("Next", systemImage: "forward.fill") { player.next() }
                .font(.title3)
                .frame(width: 48, height: 48)
                .contentShape(.circle)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(PressableStyle())
        .padding(8)
        .padding(.trailing, 6)
        .kestrelGlass(RoundedRectangle(cornerRadius: 26, style: .continuous), interactive: true)
        .frame(maxWidth: 560)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

/// The big player: cover, scrubber and every control.
@available(iOS 26.0, *)
struct KNowPlaying: View {
    @ObservedObject private var player = KMusicPlayer.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragged: Double?

    private var length: Double { player.current?.duration ?? 0 }

    var body: some View {
        let shown = dragged ?? min(1, max(0, player.progress))
        GeometryReader { geo in
            let size = max(140, min(geo.size.width - 64, geo.size.height * 0.46, 420))
            VStack(spacing: 26) {
                Spacer(minLength: 0)
                KArtwork(track: player.current, size: size)
                    .shadow(color: .black.opacity(0.35), radius: 28, y: 16)
                    // Sinks back while paused.
                    .scaleEffect(player.isPlaying || reduceMotion ? 1 : 0.86)
                    .animation(.spring(duration: 0.5, bounce: 0.25), value: player.isPlaying)
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.current?.title ?? "Nothing Playing").font(.title2.bold())
                    Text(player.current?.artist ?? "").font(.title3).opacity(0.75)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: 4) {
                    Slider(value: Binding(get: { shown }, set: { dragged = $0 })) { editing in
                        if !editing, let dragged {
                            player.seek(to: dragged)
                            self.dragged = nil
                        }
                    }
                    .tint(.white)
                    .accessibilityLabel("Position in the song")
                    HStack {
                        Text(TimeText.duration(shown * length, hundredths: false))
                        Spacer()
                        Text("-" + TimeText.duration((1 - shown) * length, hundredths: false))
                    }
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .opacity(0.75)
                }
                HStack {
                    toggle("Shuffle", "shuffle", isOn: player.shuffle) { player.shuffle.toggle() }
                    Spacer()
                    control("Previous", "backward.fill", .title) { player.previous() }
                    Spacer()
                    control(player.isPlaying ? "Pause" : "Play", player.isPlaying ? "pause.fill" : "play.fill", .largeTitle) { player.toggle() }
                    Spacer()
                    control("Next", "forward.fill", .title) { player.next() }
                    Spacer()
                    toggle("Repeat Song", "repeat.1", isOn: player.repeatOne) { player.repeatOne.toggle() }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: 480)
            .padding(.horizontal, 32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(.white)
        .background {
            let colors = KArtwork.look(of: player.current).colors.map { $0.mix(with: .black, by: 0.42) }
            MeshGradient(width: 3, height: 3, points: [[0, 0], [0.5, 0], [1, 0], [0, 0.4], [0.6, 0.45], [1, 0.6], [0, 1], [0.5, 1], [1, 1]],
                         colors: [colors[0], colors[1], colors[0], colors[1], colors[0], colors[1],
                                  colors[1].mix(with: .black, by: 0.4), colors[1].mix(with: .black, by: 0.55), colors[1].mix(with: .black, by: 0.4)])
                .ignoresSafeArea()
                .animation(.smooth(duration: 0.8), value: player.current?.id)
        }
        .environment(\.colorScheme, .dark)
        .presentationDragIndicator(.visible)
    }

    private func control(_ title: String, _ symbol: String, _ font: Font, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: symbol) {
            KDevice.tap()
            action()
        }
        .labelStyle(.iconOnly)
        .font(font)
        .contentTransition(.symbolEffect(.replace))
        .frame(width: 64, height: 64)
        .contentShape(.circle)
        .buttonStyle(PressableStyle())
    }

    private func toggle(_ title: String, _ symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: symbol, action: action)
            .labelStyle(.iconOnly)
            .font(.body.weight(.semibold))
            .frame(width: 44, height: 44)
            .background(.white.opacity(isOn ? 0.25 : 0), in: .circle)
            .opacity(isOn ? 1 : 0.7)
            .contentShape(.circle)
            .buttonStyle(PressableStyle())
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
