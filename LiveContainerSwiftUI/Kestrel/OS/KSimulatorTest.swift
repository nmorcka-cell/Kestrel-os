//
//  KSimulatorTest.swift
//  Kestrel OS
//
//  Opens a page at launch, so a test on a Mac's simulator can take a picture
//  of it (Scripts/simulator/shots.sh). It isn't in the app people install.
//
#if targetEnvironment(simulator)
import SwiftUI

@available(iOS 26.0, *)
@MainActor
enum KSimulatorTest {
    static func start(home: HomeScreenModel?) {
        guard let wish = ProcessInfo.processInfo.environment["KESTREL_SHOW"] else { return }
        let os = OSState.shared
        let parts = wish.split(separator: ":", maxSplits: 1).map(String.init)
        let value = parts.count > 1 ? parts[1] : ""
        Task {
            KPasscode.clear()
            try? await Task.sleep(for: .seconds(1))
            os.isBooting = false
            os.unlock()
            switch parts[0] {
            case "app":
                let words = value.split(separator: ",", maxSplits: 1).map(String.init)
                if let app = AppID(rawValue: words[0]) { os.open(app, payload: words.count > 1 ? words[1] : nil) }
            case "library": os.toggleAppLibrary(true)
            case "gallery": home?.isAddingWidget = true
            case "lock":
                let circle = (0...40).map { CGPoint(x: 100 + 80 * cos(Double($0) / 6.4), y: 100 + 60 * sin(Double($0) / 6.4)) }
                KPasscode.clear()
                if value != "none" { KPasscode.set(value == "words" ? "kestrel1" : "123456", kind: value == "words" ? .words : .six) }
                if value == "doodle" { KPasscode.change { $0.doodles = KDoodle([circle]).map { [$0] } } }
                if value == "pattern" { KPasscode.change { $0.pattern = KCodeHash("0-1-2-5"); $0.patternSize = 3 } }
                os.lock()
                try? await Task.sleep(for: .seconds(1))
                if value != "none" { os.askingPasscode = true }
            case "widgets":
                for (index, kind) in HomeWidgetKind.allCases.enumerated() {
                    home?.addWidget(HomeWidget(size: index == 0 ? .large : index < 3 ? .medium : .small, kinds: [kind]))
                }
            case "run":
                KTerminals.shared.run(value, title: "Test")
                os.open(.terminal)
            default: break
            }
        }
    }
}
#endif
