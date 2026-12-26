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

    var body: some View {
        let seed = abs((track?.album ?? track?.title ?? "Kestrel").hashValue)
        let hue = Double(seed % 360) / 360
        RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
            .fill(LinearGradient(colors: [Color(hue: hue, saturation: 0.7, brightness: 0.95),
                                          Color(hue: (hue + 0.15).truncatingRemainder(dividingBy: 1), saturation: 0.8, brightness: 0.55)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(Image(systemName: track == nil ? "music.note" : "music.quarternote.3").font(.system(size: size * 0.38)).foregroundStyle(.white.opacity(0.9)))
            .frame(width: size, height: size)
    }
}

@available(iOS 26.0, *)
struct KMusicApp: View {
    @ObservedObject private var player = KMusicPlayer.shared
    @State private var importing = false
    @State private var search = ""
    @State private var section = 0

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
                                            KArtwork(track: track, size: 110)
                                            Text(track.title).font(.caption.weight(.semibold)).lineLimit(1).frame(width: 110, alignment: .leading)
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
                                KArtwork(track: track, size: 44)
                                VStack(alignment: .leading) {
                                    Text(track.title).foregroundStyle(player.current?.id == track.id ? Color.accentColor : .primary)
                                    Text(track.artist).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if track.pinned { Image(systemName: "pin.fill").foregroundStyle(.orange) }
                                Text(Duration.seconds(track.duration).formatted(.time(pattern: .minuteSecond))).font(.caption).foregroundStyle(.secondary)
                            }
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
            .fileImporter(isPresented: $importing, allowedContentTypes: [.audio, .mp3, .mpeg4Audio, .wav], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result {
                    Task { await player.importFiles(urls) }
                }
            }
        }
    }

    private var miniPlayer: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                KArtwork(track: player.current, size: 46)
                VStack(alignment: .leading) {
                    Text(player.current?.title ?? "").font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(player.current?.artist ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button { player.shuffle.toggle() } label: {
                    Image(systemName: "shuffle").foregroundStyle(player.shuffle ? Color.accentColor : .secondary)
                }
                Button { player.previous() } label: { Image(systemName: "backward.fill") }
                Button { player.toggle() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.title2)
                        .contentTransition(.symbolEffect(.replace))
                }
                Button { player.next() } label: { Image(systemName: "forward.fill") }
                Button { player.repeatOne.toggle() } label: {
                    Image(systemName: "repeat.1").foregroundStyle(player.repeatOne ? Color.accentColor : .secondary)
                }
            }
            .buttonStyle(.plain)
            Slider(value: Binding(get: { player.progress }, set: { player.seek(to: $0) }))
        }
        .padding(14)
        .kestrelGlass(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }
}
