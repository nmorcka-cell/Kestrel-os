import AVFAudio
import SwiftUI

/// Plays one made sound over and over, for the metronome and Sleep Sounds.
/// Only one plays at a time, and it goes on when the window closes.
@available(iOS 26.0, *)
@MainActor
final class KLoopPlayer: ObservableObject {
    static let shared = KLoopPlayer()

    /// What is playing, like "metronome" or a noise's name.
    @Published private(set) var playing: String?
    @Published private(set) var stopsAt: Date?
    @Published var volume = 0.7 { didSet { engine.mainMixerNode.outputVolume = Float(volume) } }

    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private var stopping: Task<Void, Never>?

    private init() {}

    func play(_ name: String, samples: [Float]) {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: KSoundMaker.rate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return }
        for (index, sample) in samples.enumerated() { channel[index] = sample }
        buffer.frameLength = buffer.frameCapacity
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        node.stop()
        if node.engine == nil {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
        }
        engine.mainMixerNode.outputVolume = Float(volume)
        do {
            if !engine.isRunning { try engine.start() }
        } catch {
            return
        }
        node.scheduleBuffer(buffer, at: nil, options: .loops)
        node.play()
        playing = name
    }

    func stop() {
        stopping?.cancel()
        node.stop()
        engine.stop()
        playing = nil
        stopsAt = nil
    }

    /// Stops by itself after some minutes, or never with nil.
    func stop(after minutes: Int?) {
        stopping?.cancel()
        stopsAt = minutes.map { Date.now.addingTimeInterval(Double($0) * 60) }
        guard let stopsAt else { return }
        stopping = Task {
            while !Task.isCancelled, stopsAt > .now { try? await Task.sleep(for: .seconds(min(5, max(0.1, stopsAt.timeIntervalSinceNow)))) }
            if !Task.isCancelled { stop() }
        }
    }
}
