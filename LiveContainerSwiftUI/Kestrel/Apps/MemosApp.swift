import SwiftUI
import AVFoundation

/// Voice Memos: record with the microphone, play back, rename and share.
@available(iOS 26.0, *)
@MainActor
final class KRecorder: NSObject, ObservableObject, AVAudioRecorderDelegate {
    static let shared = KRecorder()
    nonisolated static var folder: URL { KStore.folder("Voice Memos") }

    @Published var memos: [URL] = []
    @Published var recording = false
    @Published var level: Float = 0
    @Published var playing: URL?
    @Published var started: Date?
    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var meter: Timer?

    override init() {
        super.init()
        reload()
    }

    func reload() {
        let urls = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: [.creationDateKey])) ?? []
        memos = urls.filter { $0.pathExtension == "m4a" }.sorted { a, b in
            let da = (try? a.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
            return da > db
        }
    }

    func toggleRecording() {
        if recording { stop() } else { start() }
    }

    private func start() {
        AVAudioApplication.requestRecordPermission { ok in
            Task { @MainActor in
                guard ok else { return }
                let session = AVAudioSession.sharedInstance()
                try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
                try? session.setActive(true)
                let name = "Memo \(Date().formatted(date: .abbreviated, time: .shortened)).m4a".replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: ".")
                let url = KStore.uniqueURL(in: Self.folder, name: name)
                let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1,
                                               AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue]
                self.recorder = try? AVAudioRecorder(url: url, settings: settings)
                self.recorder?.isMeteringEnabled = true
                self.recorder?.record()
                self.recording = true
                self.started = Date()
                self.meter = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
                    Task { @MainActor in
                        self.recorder?.updateMeters()
                        let power = self.recorder?.averagePower(forChannel: 0) ?? -60
                        self.level = max(0, (power + 60) / 60)
                    }
                }
            }
        }
    }

    private func stop() {
        recorder?.stop()
        recorder = nil
        meter?.invalidate()
        recording = false
        started = nil
        level = 0
        reload()
    }

    func play(_ url: URL) {
        if playing == url {
            player?.stop()
            playing = nil
            return
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
        playing = url
    }

    func delete(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
        reload()
    }
}

@available(iOS 26.0, *)
struct KMemosApp: View {
    @Environment(\.kPayload) private var payload
    @ObservedObject private var recorder = KRecorder.shared
    @State private var levels: [Float] = Array(repeating: 0, count: 60)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                List {
                    ForEach(recorder.memos, id: \.self) { url in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(url.deletingPathExtension().lastPathComponent).font(.headline)
                                if let player = try? AVAudioPlayer(contentsOf: url) {
                                    Text(Duration.seconds(player.duration).formatted(.time(pattern: .minuteSecond))).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Button { recorder.play(url) } label: {
                                Image(systemName: recorder.playing == url ? "stop.circle.fill" : "play.circle.fill").font(.title)
                            }
                            .buttonStyle(.plain)
                            ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                        }
                    }
                    .onDelete { offsets in
                        for i in offsets { recorder.delete(recorder.memos[i]) }
                    }
                }
                .overlay {
                    if recorder.memos.isEmpty {
                        ContentUnavailableView("No Recordings", systemImage: "waveform", description: Text("Tap the red button to record."))
                    }
                }
                VStack(spacing: 14) {
                    HStack(alignment: .center, spacing: 3) {
                        ForEach(levels.indices, id: \.self) { i in
                            Capsule().fill(Color.red).frame(width: 3, height: max(3, CGFloat(levels[i]) * 60))
                        }
                    }
                    .frame(height: 64)
                    if let started = recorder.started {
                        TimelineView(.periodic(from: .now, by: 0.1)) { context in
                            Text(TimeText.duration(context.date.timeIntervalSince(started), hundredths: true)).font(.title2.monospacedDigit())
                        }
                    }
                    Button { recorder.toggleRecording() } label: {
                        ZStack {
                            Circle().stroke(.secondary, lineWidth: 4).frame(width: 72, height: 72)
                            RoundedRectangle(cornerRadius: recorder.recording ? 6 : 30)
                                .fill(.red)
                                .frame(width: recorder.recording ? 30 : 58, height: recorder.recording ? 30 : 58)
                        }
                    }
                    .accessibilityLabel(recorder.recording ? "Stop recording" : "Record")
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(.bar)
            }
            .navigationTitle("Voice Memos")
            .onChange(of: recorder.level) { _, value in
                levels.removeFirst()
                levels.append(value)
            }
            .onAppear {
                if payload == "record" && !recorder.recording { recorder.toggleRecording() }
            }
        }
    }
}
