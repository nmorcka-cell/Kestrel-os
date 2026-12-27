#if targetEnvironment(simulator)
import SwiftUI

/// Only on the check branch: drives the Troubleshooter for pictures.
@available(iOS 26.0, *)
@MainActor
enum KTroubleSimulatorTest {
    static func start() {
        guard let wish = ProcessInfo.processInfo.environment["KESTREL_SHOW"] else { return }
        let os = OSState.shared, store = KProblemStore.shared
        Task {
            try? await Task.sleep(for: .seconds(1))
            os.isBooting = false
            os.unlock()
            if wish.hasPrefix("seed") {
                store.clear()
                KTrouble.report(.store, code: "STORE-HTTP", message: "The download failed with error 404.", app: "Delta", doing: "Getting Delta in Kestrel Store")
                KTrouble.report(.signing, code: "SIGN-FAILED", message: "This certificate is from team A1B2C3D4E5, but Kestrel OS was signed by team Z9Y8X7W6V5.", app: "Game", doing: "Signing Game in Kestrel Sign")
                KTrouble.report(.openApp, code: "OPEN-ERROR", message: "dlopen(/var/mobile/Containers/Data/Application/1B2C3D4E-1111-2222-3333-444455556666/Documents/Applications/com.example.game.app/Game, 0x0109): tried: 'Game' (code signature invalid (errno=1)) for sam@example.com", app: "Game", appVersion: "1.6", bundleID: "com.example.game", doing: "Opening Game")
                KTrouble.report(.terminal, code: "ALPINE", message: "zorp 7", fix: "Restart the terminal.")
                KSRun.reportProblem(["area": "windowsApp", "code": "WINE-START", "message": "Left by another process", "details": ["exit 3"]])
                try? await Task.sleep(for: .seconds(1))
                store.takeReports()
                try? await Task.sleep(for: .seconds(1))
            }
            switch wish {
            case "seed-list", "list": KTrouble.show()
            case "seed-sheet": KTrouble.show(store.problems.first { $0.code == "OPEN-ERROR" }?.message)
            case "seed-describe": KTrouble.show()
            case "notes": os.open(.notes)
            case "alert": KSignQueue.shared.installer?.errorMessage = "The IPA couldn't be unpacked. The package may be damaged, or there may not be enough free space."
            case "crash-signal": os.open(.notes); try? await Task.sleep(for: .seconds(4)); raise(SIGSEGV)
            case "crash-trap": os.open(.clock); try? await Task.sleep(for: .seconds(4)); fatalError("test")
            case "crash-exception": try? await Task.sleep(for: .seconds(4)); NSException(name: .genericException, reason: "A test for sam@example.com", userInfo: nil).raise()
            default: break
            }
            try? await Task.sleep(for: .seconds(3))
            for problem in store.problems { print("PROBLEM \(problem.area) \(problem.code) x\(problem.count) doing=\(problem.doing ?? "-") msg=\(problem.message) details=\(problem.details) log=\(problem.log.count)") }
            for check in await KCheck.run() { print("CHECK \(check.id): \(check.detail) \(check.result)") }
            if let first = store.problems.first {
                print("MESSAGE\n" + KChatbotMessage.write(for: first, advice: KProblemGuide.advice(for: first, in: KGuest.situation(for: first)), setup: KTroubleSetup.current, names: KTroubleSetup.privateNames))
            }
            if let file = try? KTroubleLog.export(heading: "test", problems: store.problems, names: KTroubleSetup.privateNames), let text = try? String(contentsOf: file, encoding: .utf8) { print("LOGFILE \(text.count)\n" + text.suffix(1500)) }
            fflush(stdout)
        }
    }
}
#endif
