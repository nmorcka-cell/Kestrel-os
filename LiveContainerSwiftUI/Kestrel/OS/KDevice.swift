import SwiftUI
import AVFoundation
import UIKit

/// The real device under Kestrel OS: screen brightness, the flashlight and
/// the battery. Everything here is what iOS lets an app read or change.
@available(iOS 26.0, *)
@MainActor
enum KDevice {
    static func currentBrightness() -> Double {
        Double(UIScreen.main.brightness)
    }

    static func setBrightness(_ value: Double) {
        let clamped = CGFloat(min(max(value, 0.02), 1))
        if abs(UIScreen.main.brightness - clamped) > 0.005 {
            UIScreen.main.brightness = clamped
        }
    }

    static var hasTorch: Bool {
        AVCaptureDevice.default(for: .video)?.hasTorch ?? false
    }

    static func setTorch(_ on: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            if on {
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            } else {
                device.torchMode = .off
            }
            device.unlockForConfiguration()
        } catch {
            // The camera may be in use by another app.
        }
    }

    /// Light taps on buttons, when Settings > Sounds & Haptics allows them.
    static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard UserDefaults.standard.object(forKey: SettingsKey.haptics) as? Bool ?? true else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

/// The real battery, read from iOS, with an estimate of the time to full.
@available(iOS 26.0, *)
@MainActor
final class KBattery: ObservableObject {
    static let shared = KBattery()

    @Published private(set) var level: Double = 1
    @Published private(set) var state: UIDevice.BatteryState = .unknown
    @Published private(set) var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    /// Samples taken while charging, to estimate the time to full.
    private var samples: [(Date, Double)] = []
    private var timer: Timer?

    private init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        read()
        NotificationCenter.default.addObserver(forName: UIDevice.batteryLevelDidChangeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in KBattery.shared.read() }
        }
        NotificationCenter.default.addObserver(forName: UIDevice.batteryStateDidChangeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in KBattery.shared.read() }
        }
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { _ in
            Task { @MainActor in KBattery.shared.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            Task { @MainActor in KBattery.shared.read() }
        }
    }

    func read() {
        let raw = UIDevice.current.batteryLevel
        level = raw < 0 ? 1 : Double(raw)
        state = UIDevice.current.batteryState
        if isCharging {
            samples.append((Date(), level))
            samples = samples.filter { Date().timeIntervalSince($0.0) < 3600 }
        } else {
            samples.removeAll()
        }
        KBatteryHistory.record(level)
    }

    var isCharging: Bool { state == .charging || state == .full }

    var percent: Int { Int((level * 100).rounded()) }

    /// Minutes until full, from how fast it charged in the last hour.
    var minutesToFull: Int? {
        guard isCharging, level < 0.995, let first = samples.first, let last = samples.last,
              last.1 > first.1 else { return nil }
        let rate = (last.1 - first.1) / last.0.timeIntervalSince(first.0)
        guard rate > 0 else { return nil }
        return Int((1 - level) / rate / 60)
    }

    var symbol: String {
        if isCharging { return "battery.100percent.bolt" }
        switch level {
        case ..<0.13: return "battery.0percent"
        case ..<0.38: return "battery.25percent"
        case ..<0.63: return "battery.50percent"
        case ..<0.88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
}

/// The battery level each hour of the last day, for Settings > Battery.
@available(iOS 26.0, *)
enum KBatteryHistory {
    private static let key = "os.batteryHistory"

    static func record(_ level: Double) {
        var points = load()
        let hour = floor(Date().timeIntervalSince1970 / 3600) * 3600
        points.removeAll { $0.time == hour || Date().timeIntervalSince1970 - $0.time > 86400 }
        points.append(Point(time: hour, level: level))
        if let data = try? JSONEncoder().encode(points) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    struct Point: Codable, Identifiable {
        var time: TimeInterval
        var level: Double
        var id: TimeInterval { time }
        var date: Date { Date(timeIntervalSince1970: time) }
    }

    static func load() -> [Point] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let points = try? JSONDecoder().decode([Point].self, from: data) else { return [] }
        return points.sorted { $0.time < $1.time }
    }
}

/// Files Kestrel OS keeps for itself, in Documents/Kestrel.
@available(iOS 26.0, *)
enum KStore {
    static var root: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("Kestrel", isDirectory: true)
    }

    /// A folder under Documents/Kestrel, made if it isn't there.
    static func folder(_ name: String) -> URL {
        let url = root.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func load<T: Decodable>(_ type: T.Type, from name: String) -> T? {
        let url = folder("Data").appendingPathComponent(name)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func save<T: Encodable>(_ value: T, to name: String) {
        let url = folder("Data").appendingPathComponent(name)
        if let data = try? JSONEncoder().encode(value) {
            try? data.write(to: url, options: .atomic)
        }
    }

    /// A file name that isn't taken in a folder yet.
    static func uniqueURL(in folder: URL, name: String) -> URL {
        var url = folder.appendingPathComponent(name)
        let base = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            n += 1
        }
        return url
    }
}
