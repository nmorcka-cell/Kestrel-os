import Foundation

/// Something Kestrel OS can do about a problem when the person taps a button.
enum KFixAction: String, Equatable, Sendable {
    case openCertificates, openSigner, openJIT, openStorage, openAppManager, openStore, openTweaks, openUpdate
    /// Signs the app again. Its data stays.
    case signAgain
    /// Takes the app's tweaks out of use. The tweak files stay.
    case turnOffTweaks
    /// Sets Launch with JIT for the app.
    case launchWithJIT
    /// Opens the app once more.
    case openAppAgain
    case openLocalDevVPN

    var title: String {
        switch self {
        case .openCertificates: "Open Certificates"
        case .openSigner: "Open the Signer"
        case .openJIT: "Open JIT Settings"
        case .openStorage: "See Storage"
        case .openAppManager: "Open App Manager"
        case .openStore: "Open Kestrel Store"
        case .openTweaks: "Open Perch"
        case .openUpdate: "Open Software Update"
        case .signAgain: "Sign the App Again"
        case .turnOffTweaks: "Turn Off Its Tweaks"
        case .launchWithJIT: "Turn On Launch with JIT"
        case .openAppAgain: "Open the App Again"
        case .openLocalDevVPN: "Open LocalDevVPN"
        }
    }

    var symbol: String {
        switch self {
        case .openCertificates, .signAgain: "signature"
        case .openSigner: "apps.ipad"
        case .openJIT, .launchWithJIT: "bolt.fill"
        case .openStorage: "internaldrive"
        case .openAppManager: "square.stack.3d.up"
        case .openStore: "bag"
        case .openTweaks, .turnOffTweaks: "puzzlepiece.extension"
        case .openUpdate: "arrow.down.circle"
        case .openAppAgain: "arrow.up.forward.app"
        case .openLocalDevVPN: "network"
        }
    }

    /// The question to ask first, for what changes something.
    func question(app: String) -> String? {
        switch self {
        case .signAgain: "Sign \(app) again? Its data stays."
        case .turnOffTweaks: "Open \(app) without its tweaks from now on? The tweak files stay, and the Troubleshooter can turn them on again."
        case .launchWithJIT: "Ask for JIT each time \(app) opens? You can turn this off in App Manager."
        default: nil
        }
    }

    var needsApp: Bool {
        switch self {
        case .signAgain, .turnOffTweaks, .launchWithJIT, .openAppAgain: true
        default: false
        }
    }
}

/// What a problem means and what to try.
struct KAdvice: Equatable, Sendable {
    var title: String
    var what: String
    /// Nil when Kestrel OS doesn't know the cause. The page says so.
    var cause: String?
    var steps: [String]
    var actions: [KFixAction] = []
}

/// Turns errors into plain words.
enum KProblemGuide {
    /// What the iPad was like, where it changes the advice.
    struct Situation: Equatable, Sendable {
        var hasCertificate = true
        var hasTweaks = false
        /// The 1 App ID version has no helper extension, so built-in JIT can't run.
        var canUseBuiltInJIT = false
        var freeBytes: Int64?
    }

    static func isOffline(_ message: String) -> Bool {
        let text = message.lowercased()
        return ["appears to be offline", "no internet connection", "not connected to the internet", "network connection was lost", "-1009", "-1005"].contains { text.contains($0) }
    }

    static func advice(for problem: KProblem, in situation: Situation = Situation()) -> KAdvice {
        let text = ([problem.message] + problem.details).joined(separator: "\n").lowercased().replacingOccurrences(of: "’", with: "'")
        let app = problem.app ?? "the app"
        if problem.code == KProblem.noError {
            return KAdvice(title: "A problem without an error", what: "Something doesn't work the way it should, and Kestrel OS saw no error.", cause: nil,
                           steps: ["Close the app and open it again.", "Restart Kestrel OS.", "Restart the iPad."])
        }
        var advice = crash(problem, text: text, app: app, situation: situation)
            ?? rules.lazy.compactMap { $0(Case(problem: problem, text: text, app: app, situation: situation)) }.first
            ?? unknown(problem, app: app)
        // The part that failed knows its own errors best, so what it suggests comes first.
        if let fix = problem.fix, !fix.isEmpty, !advice.steps.contains(fix) { advice.steps.insert(fix, at: 0) }
        if problem.app == nil || problem.area == .terminal { advice.actions.removeAll(where: \.needsApp) }
        return advice
    }

    private struct Case {
        let problem: KProblem
        let text: String
        let app: String
        let situation: Situation

        func has(_ words: String...) -> Bool { words.contains { text.contains($0) } }
        func isIn(_ areas: KProblemArea...) -> Bool { areas.contains(problem.area) }

        /// The number in "error 404" or "status code: 404".
        var webStatus: Int? {
            guard let range = text.range(of: "(error|status(?: code)?|http)[ :=]{1,3}[1-5][0-9]{2}\\b", options: .regularExpression) else { return nil }
            return Int(text[range].suffix(3))
        }
    }

    // MARK: Crashes

    private static func crash(_ problem: KProblem, text: String, app: String, situation: Situation) -> KAdvice? {
        let isKestrel = problem.area == .kestrel
        let name = isKestrel ? "Kestrel OS" : app
        let jitWasOff = text.contains("jit in that app: off")
        let ownFix = isKestrel
            ? "Open it again. After two quick crashes in a row, Kestrel OS starts in a simpler safe mode, so you can still get in."
            : "Open \(app) once more. Some crashes happen only once."

        if text.contains("codesigning") || text.contains("invalid page") {
            return KAdvice(title: "iPadOS stopped \(name)", what: "iPadOS ended it because part of its code isn't signed the way iPadOS wants.",
                           cause: jitWasOff ? "A broken signature, or an app that makes code while it runs and needs JIT." : "A broken signature in the app or in one of its tweaks.",
                           steps: isKestrel ? ["Refresh Kestrel OS in SideStore."] : ["Sign the app again.", "If it still happens, turn off its tweaks."],
                           actions: isKestrel ? [] : [.signAgain] + (situation.hasTweaks ? [.turnOffTweaks] : []))
        }
        if text.contains("8badf00d") || text.contains("watchdog") {
            return KAdvice(title: "\(name) took too long", what: "It stopped answering, so iPadOS closed it.",
                           cause: "It was busy or stuck for many seconds, often while it opened.",
                           steps: ["Close other apps and open it again.", "If it happens every time, get a different version of the app."], actions: [.openAppAgain])
        }
        switch problem.code {
        case "CLOSED-MEMORY":
            return KAdvice(title: "\(name) probably ran out of memory", what: "It closed suddenly, shortly after iPadOS warned that memory was low.",
                           cause: "Most likely iPadOS closed it to free memory. Big games and emulators do this most.",
                           steps: ["Close your other apps, then open it again.", "Turn down graphics or resolution in the app if it has settings for them.", "Restart the iPad if it keeps happening."],
                           actions: [.openAppAgain])
        case "CLOSED-SUDDENLY", "CLOSED-STARTING":
            let early = problem.code == "CLOSED-STARTING"
            return KAdvice(title: early ? "\(name) closed while it was opening" : "\(name) closed suddenly",
                           what: "It ended without leaving an error, so Kestrel OS can't see why.", cause: nil,
                           steps: isKestrel ? [ownFix, "If it keeps happening, copy the message below for your AI chatbot."]
                               : [ownFix, "Sign it again. A damaged signature makes apps close without an error."]
                               + (situation.hasTweaks ? ["Turn off its tweaks and see if it opens."] : [])
                               + (jitWasOff ? ["If it's an emulator, it may need JIT."] : []),
                           actions: isKestrel ? [] : [.openAppAgain, .signAgain] + (situation.hasTweaks ? [.turnOffTweaks] : []))
        case "QUIT-EARLY":
            return KAdvice(title: "\(app) closed itself", what: "It didn't crash. The app decided to quit right after it opened.",
                           cause: "Some apps quit when they notice they're running outside the App Store, or that something they need is missing.",
                           steps: ["Try a different version of the app.", situation.hasTweaks ? "Turn off its tweaks and see if it stays open." : "Check whether its developer says it works when sideloaded."],
                           actions: situation.hasTweaks ? [.turnOffTweaks] : [])
        case "CRASH-EXCEPTION":
            if text.contains("app group") || text.contains("containerurl") || text.contains("entitlement") || text.contains("icloud") || text.contains("cloudkit") {
                return KAdvice(title: "\(app) needs a permission it can't have here", what: "It crashed when it asked iPadOS for something that only its original signature allows, like iCloud or a shared folder.",
                               cause: "Apps in Kestrel OS run with Kestrel OS's own permissions.",
                               steps: ["Look for a version of the app made for sideloading.", "Or install it on the iPad's own Home Screen with the signer in Kestrel Sign."], actions: [.openSigner])
            }
            if text.contains("unrecognized selector") {
                return KAdvice(title: "\(name) crashed", what: "It called something that isn't there.",
                               cause: situation.hasTweaks ? "Often a tweak made for another version of the app." : "Often an app made for another version of iPadOS.",
                               steps: situation.hasTweaks ? ["Turn off its tweaks and open it again."] : ["Get the newest version of the app."],
                               actions: isKestrel ? [] : situation.hasTweaks ? [.turnOffTweaks] : [.openAppAgain])
            }
            return KAdvice(title: "\(name) crashed", what: "It ran into an error of its own and stopped. The exact error is below.", cause: nil,
                           steps: [ownFix] + (isKestrel ? [] : ["Get the newest version of the app."]) + (situation.hasTweaks && !isKestrel ? ["Turn off its tweaks and see if it still crashes."] : []),
                           actions: isKestrel ? [] : [.openAppAgain] + (situation.hasTweaks ? [.turnOffTweaks] : []))
        case let code where code.hasPrefix("CRASH-SIGNAL-"):
            if text.contains("crashed in: "), text.contains(".dylib"), situation.hasTweaks, !text.contains("crashed in: lib"), !isKestrel {
                return KAdvice(title: "A tweak crashed \(app)", what: "The crash happened inside an added library, not in the app itself.",
                               cause: "Most likely a tweak that doesn't fit this version of the app.",
                               steps: ["Turn off its tweaks and open it again.", "If that works, turn the tweaks on one at a time to find the one."], actions: [.turnOffTweaks, .openTweaks])
            }
            if code.hasSuffix("-5") || code.hasSuffix("-4"), jitWasOff, !isKestrel {
                return KAdvice(title: "\(app) crashed", what: "It stopped at an instruction the iPad couldn't run. JIT was off.",
                               cause: "Emulators do this when they need JIT. Other apps do it when they find an error of their own, so this isn't certain.",
                               steps: ["If it's an emulator, look in its settings for an interpreter or \"no JIT\" mode.", "Otherwise get the newest version of the app."] + jitSteps(situation),
                               actions: situation.canUseBuiltInJIT ? [.launchWithJIT, .openJIT] : [.openAppAgain])
            }
            return KAdvice(title: "\(name) crashed", what: "It did something iPadOS doesn't allow, like using memory that isn't its own, and was closed.", cause: nil,
                           steps: [ownFix] + (isKestrel ? ["If it keeps happening, copy the message below for your AI chatbot."] : ["Sign it again.", "Get the newest version of the app."])
                               + (situation.hasTweaks && !isKestrel ? ["Turn off its tweaks and see if it still crashes."] : []),
                           actions: isKestrel ? [] : [.openAppAgain, .signAgain] + (situation.hasTweaks ? [.turnOffTweaks] : []))
        default:
            return nil
        }
    }

    private static func jitSteps(_ situation: Situation) -> [String] {
        situation.canUseBuiltInJIT ? ["Turn on Launch with JIT for it, then open it again."]
            : ["Built-in JIT can't run in this version of Kestrel OS, because it needs a helper that the 1 App ID version leaves out."]
    }

    // MARK: Rules, from the most exact to the most general

    private static let rules: [@Sendable (Case) -> KAdvice?] = [
        // The app's own data and place
        { c in
            guard c.has("bookmark resolution") else { return nil }
            return KAdvice(title: "The app's data folder can't be reached", what: "\(c.app) keeps its data in a folder outside Kestrel OS, and that folder didn't answer.",
                           cause: "The drive or cloud folder is disconnected, was moved, or iPadOS took back the permission.",
                           steps: ["Connect the drive, or open the folder once in the Files app.", "If it still fails, choose the folder again in the app's settings in Kestrel OS."], actions: [.openAppManager])
        },
        // Network
        { c in
            guard isOffline(c.text) else { return nil }
            return KAdvice(title: "There's no internet connection", what: "Kestrel OS couldn't reach the internet, or lost it halfway.",
                           cause: "Wi-Fi or cellular data is off, weak or switched during the download.", steps: ["Check Wi-Fi in the iPad's own Settings.", "Turn off any VPN except LocalDevVPN.", "Try again."])
        },
        { c in
            guard c.has("ssl error", "secure connection", "certificate for this server is invalid", "-1200", "-1202") else { return nil }
            return KAdvice(title: "The site's security couldn't be checked", what: "The connection wasn't safe, so Kestrel OS stopped it.",
                           cause: "The site's certificate is broken or expired, the iPad's clock is wrong, or the network changes traffic, as some schools and hotels do.",
                           steps: ["Check that the date and time are right in the iPad's own Settings.", "Try another network.", "If only this site fails, its owner has to fix it."])
        },
        { c in
            guard c.has("hostname could not be found", "server with the specified hostname", "-1003") else { return nil }
            return KAdvice(title: "The address doesn't exist", what: "No server answers to this address.", cause: "A typing mistake, or a site that has shut down. An ad blocker can cause it too.",
                           steps: ["Check the address for mistakes.", "If it used to work, look for the source's new address."])
        },
        { c in
            guard c.isIn(.store, .install, .update, .tweak, .terminal, .widget, .signer, .windowsApp), let status = c.webStatus else { return nil }
            switch status {
            case 401 where c.isIn(.update):
                return KAdvice(title: "GitHub didn't accept your token", what: "The token in Software Update doesn't work any more.", cause: "It expired, was deleted or was pasted with a piece missing.",
                               steps: ["Make a new read-only token on GitHub.", "Paste it in Settings > Software Update."], actions: [.openUpdate])
            case 401, 403:
                return KAdvice(title: "The site said no", what: "The server answered, but doesn't let Kestrel OS have the file (error \(status)).", cause: "The link needs a sign-in, has run out, or blocks downloads from apps.",
                               steps: ["Open the source's own page and get a fresh link.", "Or download the file in a browser and add it from Files."])
            case 404, 410:
                return KAdvice(title: "The file isn't there any more", what: "The server works, but has nothing at this link (error \(status)).", cause: "The file was moved or deleted. Old links in a source do this.",
                               steps: ["Refresh the source and try again.", "Try another version of the app, or another source."])
            case 429:
                return KAdvice(title: "Too many tries", what: "The server asked for a break (error 429).", cause: "Many requests in a short time.", steps: ["Wait about an hour, then try again."])
            case 500...:
                return KAdvice(title: "The site has a problem", what: "The server ran into an error of its own (error \(status)).", cause: "Something is broken or overloaded on their side.", steps: ["Try again later. Nothing on your iPad needs to change."])
            default: return nil
            }
        },
        { c in
            guard c.has("free space", "no space left", "out of space", "enough space", "enospc", "code=640", "disk is full") else { return nil }
            if c.has("may be damaged"), let free = c.situation.freeBytes, free > 3_000_000_000 { return nil }
            return KAdvice(title: "There may not be enough space", what: "Kestrel OS couldn't write the files.",
                           cause: "Installing needs about three times the size of the .ipa: for the file, the unpacked app and the signed copy.",
                           steps: ["Delete .ipa files you no longer need in Kestrel Sign.", "Free some space in the iPad's own Settings > General > iPad Storage.", "Try again."], actions: [.openStorage])
        },
        // The .ipa itself
        { c in
            guard c.has("still encrypted", "fairplay", "is encrypted", "cryptid") else { return nil }
            return KAdvice(title: "This app is locked by the App Store", what: "The .ipa is still encrypted, so only the App Store's own copy can open.", cause: "It was copied from an App Store app without being decrypted.",
                           steps: ["Ask the developer for an unencrypted .ipa, or get it from their own page.", "Kestrel OS can't remove the encryption."])
        },
        { c in
            guard c.has("isn't an ipa package", "didn't download as an app", "app bundle not found.", "has no ios app inside", "provide an ipa file", "isn't a working .ipa") else { return nil }
            return KAdvice(title: "This file isn't an app", what: "Kestrel OS looked inside and found no iPad app.", cause: "Often a web page saved with the name .ipa, because the link needed a sign-in or had run out.",
                           steps: ["Download it again from the app's own page.", "Check its size in Files. A real app is almost never smaller than 1 MB."], actions: [.openStore])
        },
        { c in
            guard c.has("couldn't be unpacked", "failed to unzip", "unarchive", "corrupt", "read app's info.plist", "failed to initialize appinfo") else { return nil }
            return KAdvice(title: "The file is damaged", what: "The app couldn't be unpacked.", cause: "The download stopped early, or the file was broken to begin with.",
                           steps: ["Delete it and download it again.", "If it fails the same way, get it from another place."])
        },
        { c in
            guard c.has("another app. try again once", "already downloading another", "already working on another") else { return nil }
            return KAdvice(title: "Kestrel OS is still busy", what: "It installs one app at a time, and one is still going.", cause: "Another install or download hasn't finished.", steps: ["Wait for it to finish, then try again.", "If it seems stuck, press and hold the installing icon to stop it."])
        },
        // 32-bit and JIT, before signing: their messages also mention signing
        { c in
            guard c.has("32-bit", "32bit") else { return nil }
            return KAdvice(title: "This is a very old app", what: "It was made for 32-bit iPads. New iPads can only run it through an emulator app, with JIT.", cause: c.has("emulator") ? "No 32-bit emulator is chosen, or it was deleted." : "JIT was off.",
                           steps: ["Look for a newer, 64-bit version of the app.", "Otherwise choose an emulator in Settings > Advanced > 32-Bit Emulator."] + jitSteps(c.situation), actions: [.openJIT])
        },
        { c in
            guard c.has("helper extension", "1 app id version") else { return nil }
            return KAdvice(title: "Built-in JIT can't run in this version", what: "It needs a helper extension, and the version of Kestrel OS that uses one app ID has none.", cause: "Free Apple Accounts get few app IDs, so this version leaves the helper out.",
                           steps: ["In an emulator's settings, look for an interpreter or \"no JIT\" mode.", "Turn off Launch with JIT for apps that run without it, in App Manager."], actions: [.openAppManager])
        },
        { c in
            guard c.isIn(.jit) || c.has("jit") && !c.has("jit-less", "jitless"), c.has("pairing", "pair record") else { return nil }
            return KAdvice(title: "The pairing file is missing or old", what: "JIT talks to the iPad with a pairing file, and there isn't one that works.", cause: "It was never imported, or an iPadOS update or a reset made it stop working.",
                           steps: ["Make a new pairing file with iloader on a computer.", "Import it in Settings > JIT."], actions: [.openJIT])
        },
        { c in
            guard c.isIn(.jit, .signer), c.has("vpn", "tunnel", "connection refused", "timed out", "could not connect", "no route", "unreachable", "minimuxer") else { return nil }
            return KAdvice(title: "The iPad didn't answer", what: "Kestrel OS talks to the iPad itself through LocalDevVPN, and that connection failed.", cause: "LocalDevVPN is off, another VPN took its place, or Wi-Fi is off.",
                           steps: ["Open LocalDevVPN and tap Connect.", "Turn off other VPNs.", "Keep Wi-Fi on, then try again."], actions: [.openLocalDevVPN])
        },
        { c in
            guard c.isIn(.jit) || c.has("developer mode"), c.has("developer mode") else { return nil }
            return KAdvice(title: "Developer Mode may be off", what: "iPadOS only allows this with Developer Mode on.", cause: "It's off, or was turned off by an iPadOS update.",
                           steps: ["In the iPad's own Settings, open Privacy & Security > Developer Mode and turn it on. The iPad restarts.", "Connect LocalDevVPN and try again."], actions: [.openJIT])
        },
        { c in
            guard c.isIn(.jit), c.has("developer disk", "ddi", "image mount", "mount") else { return nil }
            return KAdvice(title: "The developer files are missing", what: "JIT needs a small set of developer files, and they aren't in place.", cause: "They weren't downloaded, or they are for another iPadOS version.", steps: ["Download them again in Settings > JIT."], actions: [.openJIT])
        },
        { c in
            guard c.has("jit is off", "jit was not enabled", "jit is required") else { return nil }
            return KAdvice(title: "This app asks for JIT, and JIT is off", what: "\(c.app) is set to open with JIT.", cause: "Built-in JIT isn't turned on.",
                           steps: c.situation.canUseBuiltInJIT ? ["Set up JIT in Settings > JIT, then open the app again."] : ["Turn off Launch with JIT for it in App Manager, and use the app's own \"no JIT\" mode if it has one."] + jitSteps(c.situation),
                           actions: c.situation.canUseBuiltInJIT ? [.openJIT] : [.openAppManager])
        },
        { c in
            guard c.isIn(.jit) else { return nil }
            return KAdvice(title: "JIT didn't turn on", what: "Kestrel OS tried to turn on JIT for \(c.app), and it failed.", cause: nil,
                           steps: ["Check that LocalDevVPN is connected and Developer Mode is on.", "Restart the iPad and try once more.", "On M4 and newer chips, only apps made for iPadOS 26's JIT can use it."], actions: [.openJIT, .openLocalDevVPN])
        },
        // Signing
        { c in
            guard c.has("password doesn't open", "wrong password", "check the password") else { return nil }
            return KAdvice(title: "The certificate's password is wrong", what: "The .p12 file didn't open with that password.", cause: "A typing mistake, or the password of another file.",
                           steps: ["Type it again and watch for capital letters.", "If SideStore made the file, export it again and choose a new password."], actions: [.openCertificates])
        },
        { c in
            guard c.has("different team id", "but team", "signed by team", "same team", "bundle id mismatch", "teamidmismatch") else { return nil }
            return KAdvice(title: "The certificate is from another team", what: "iPadOS only opens apps in Kestrel OS that are signed by the team that signed Kestrel OS.", cause: "The certificate belongs to another Apple Account than the one that installed Kestrel OS.",
                           steps: ["In SideStore, export the signing certificate as a .p12.", "Add it in Kestrel Sign > Certificates and put it in use.", "Sign the app again."], actions: [.openCertificates, .signAgain])
        },
        { c in
            guard c.isIn(.signing, .openApp, .crash, .install, .signer, .kestrel, .other), c.has("revoked", "has expired", "certificate expired", "certificate is expired", "cert expired") else { return nil }
            return KAdvice(title: "The certificate no longer works", what: "It expired or was revoked, so iPadOS doesn't open what it signed.", cause: "With a free Apple Account, a new certificate made in another signing app can revoke the old one.",
                           steps: ["Refresh Kestrel OS in SideStore.", "Export the new certificate there and add it in Kestrel Sign.", "Sign your apps again."], actions: [.openCertificates])
        },
        { c in
            guard c.has("no signing certificate", "no certificate to sign", "find signing certificate", "add the certificate", "certnotimported", "must import", "there is no certificate") else { return nil }
            return KAdvice(title: "Kestrel OS has no certificate", what: "Apps need to be signed, and there is no certificate to do it with.", cause: "It was never added, or it was cleared.",
                           steps: ["In SideStore's settings, tap Export Signing Certificate and save the .p12 to Files.", "Add it in Kestrel Sign > Certificates.", "Open or install the app again."], actions: [.openCertificates])
        },
        { c in
            guard c.has("keychain") else { return nil }
            return KAdvice(title: "The Keychain didn't answer", what: "Kestrel OS keeps certificates in the iPad's Keychain, and it couldn't be read.", cause: "The iPad was locked, or Kestrel OS was installed again with another account.",
                           steps: ["Unlock the iPad and try again.", "If it keeps failing, remove the certificate in Kestrel Sign and add it again."], actions: [.openCertificates])
        },
        { c in
            guard c.has("maximum number of app", "app id limit", "10 app ids", "app ids", "maximum app id") else { return nil }
            return KAdvice(title: "Your Apple Account is out of app IDs", what: "A free Apple Account can make 10 app IDs in 7 days, and they are used up.", cause: "Each app put on the iPad's own Home Screen uses at least one.",
                           steps: ["Wait until the oldest one runs out. The signer shows when.", "Meanwhile, run the app inside Kestrel OS, which uses none."], actions: [.openSigner])
        },
        { c in
            guard c.isIn(.signer), c.has("entitlements couldn't be written") else { return nil }
            return KAdvice(title: "The app's entitlements couldn't be changed", what: "Your choices on its Entitlements page couldn't be written into the app, so it wasn't installed.", cause: nil,
                           steps: ["Open the app's Entitlements page in Kestrel Sign and tap Reset This App.", "Install it again as it is."], actions: [.openSigner])
        },
        { c in
            guard c.isIn(.signer), c.has("anisette") else { return nil }
            return KAdvice(title: "The anisette server didn't work", what: "Apple's sign-in needs a small piece of data from an anisette server, and it didn't come.", cause: "The server is down or overloaded.",
                           steps: ["Pick another server in Kestrel Sign > Home Screen > Anisette and test it.", "Or make anisette on the iPad."], actions: [.openSigner])
        },
        { c in
            guard c.isIn(.signer), c.has("verification code", "two-factor", "incorrect", "apple id or password", "-20101", "-22406") else { return nil }
            return KAdvice(title: "Apple didn't accept the sign-in", what: "The password or the code was turned down.", cause: "A typing mistake, or a code that had run out.",
                           steps: ["Try again with a fresh code from a trusted device.", "After several failed tries, wait an hour. Apple blocks sign-ins for a while."], actions: [.openSigner])
        },
        // Loading an app's code
        { c in
            guard c.has("code signature", "not valid for use in process", "library load denied", "sandbox blocked mmap", "didn't accept its signature", "invalid signature", "needs to be signed", "was signed successfully, but", "while it signed") else { return nil }
            return KAdvice(title: "The app's signature isn't right", what: "iPadOS checked \(c.app) and didn't accept how it's signed.", cause: "The certificate changed after the app was signed, or signing stopped halfway.",
                           steps: ["Sign the app again.", "If that fails, check the certificate in Kestrel Sign.", "As a last step, install the app again over the old one. That keeps its data."], actions: [.signAgain, .openCertificates])
        },
        { c in
            guard c.has("symbol not found", "symbol missing") else { return nil }
            return KAdvice(title: "The app needs another iPadOS version", what: "It uses a part of iPadOS that isn't in yours.", cause: "The app, or a tweak in it, was made for a newer or much older version.",
                           steps: ["Get a version of the app made for your iPadOS.", c.situation.hasTweaks ? "Turn off its tweaks and see if it opens." : "Or update iPadOS."], actions: c.situation.hasTweaks ? [.turnOffTweaks] : [])
        },
        { c in
            guard c.has("jailbreak", "arm64e", "springboard") else { return nil }
            return KAdvice(title: "This tweak needs a jailbreak", what: "It changes iPadOS itself, or needs a library that only a jailbreak has.", cause: "Kestrel OS can put tweaks into the apps it runs, not into iPadOS.",
                           steps: ["Look for a version made for sideloaded apps, often called jailed or rootless with no other packages needed."], actions: [.openTweaks])
        },
        { c in
            guard c.has("library not loaded", "image not found", "incompatible architecture", "mach-o", "dlopen", "no such file") && c.isIn(.openApp, .crash, .tweak, .signing) else { return nil }
            return KAdvice(title: "A piece of the app is missing", what: "\(c.app) asked for a library that isn't there or that this iPad can't load.", cause: c.situation.hasTweaks ? "The .ipa is incomplete, or one of its tweaks needs another tweak." : "The .ipa is incomplete or was made for another kind of device.",
                           steps: (c.situation.hasTweaks ? ["Turn off its tweaks and open it again."] : []) + ["Install the app again from a fresh .ipa. Installing over the old one keeps its data."], actions: (c.situation.hasTweaks ? [.turnOffTweaks] : []) + [.signAgain])
        },
        { c in
            guard c.has("app not found", "app bundle not found!", "lcappinfo", "container not found", "executable path not found") else { return nil }
            return KAdvice(title: "Kestrel OS can't find the app's files", what: "The icon is there, but part of the app is gone.", cause: "An install that was cut short, or files that were deleted.",
                           steps: ["Install the app again over the old one. That keeps its data if it's still there."], actions: [.signAgain])
        },
        { c in
            guard c.has("returned from its main function") else { return nil }
            return KAdvice(title: "\(c.app) stopped right away", what: "It started, then ended by itself without showing anything.", cause: "Apps that aren't normal apps do this, like app extensions and command line tools.", steps: ["Check that the .ipa is made for iPad or iPhone.", "Try another version."])
        },
        { c in
            guard c.has("is open. close it", "is running", "still open") else { return nil }
            return KAdvice(title: "The app is still open", what: "Kestrel OS can't change \(c.app) while it runs.", cause: "It's in a window or in the background.", steps: ["Close the app, then try again."])
        },
        { c in
            guard c.has("development certificate", "get-task-allow") else { return nil }
            return KAdvice(title: "Kestrel OS has the wrong kind of signature", what: "It was signed with a distribution certificate, and running apps inside it needs a development one.", cause: "Some paid signing services sign this way.", steps: ["Install Kestrel OS with SideStore and your own Apple Account."], actions: [])
        },
        { c in
            guard c.has("authentication didn't pass") else { return nil }
            return KAdvice(title: "The app stayed locked", what: "Face ID or the passcode didn't go through, so \(c.app) wasn't opened.", cause: "The check was cancelled or failed.", steps: ["Try again and finish the check."])
        },
        // Sources and lists
        { c in
            guard c.isIn(.store, .update, .widget, .signer), c.has("correct format", "is missing", "couldn't be read", "couldn't read this source") else { return nil }
            return KAdvice(title: "The answer didn't make sense", what: "The server sent something, but not the list Kestrel OS expected.", cause: "The address isn't an AltStore or SideStore source, or the source has a mistake in it.",
                           steps: ["Check that the address is the source's own .json link.", "If it used to work, its owner has to fix it."], actions: c.isIn(.store) ? [.openStore] : [])
        },
        { c in
            guard c.has("package list at this address", "cydia or sileo repo") else { return nil }
            return KAdvice(title: "This isn't a tweak source", what: "Perch found no list of packages there.", cause: "The address is wrong, or the repo has closed.", steps: ["Check the address on the repo's own page."], actions: [.openTweaks])
        },
        { c in
            guard c.has("paid tweak") else { return nil }
            return KAdvice(title: "This tweak costs money", what: "Perch can't buy tweaks.", cause: "It has to be bought from its own store.", steps: ["Buy it on the repo's site, download the .deb and add it from Files."], actions: [.openTweaks])
        },
        // Last, because "timed out" fits many places
        { c in
            guard c.has("timed out", "could not connect to the server", "-1001", "-1004") else { return nil }
            return KAdvice(title: "The server didn't answer", what: "Kestrel OS waited, but nothing came back.", cause: "The server is down or slow, or the connection is weak.", steps: ["Try again in a few minutes.", "Try another network if you can."])
        },
        { c in
            guard c.has("already here", "already added") else { return nil }
            return KAdvice(title: "You already have this", what: "It was added before, so nothing changed.", cause: "The same file or address was added twice.", steps: ["Nothing to do."])
        }
    ]

    private static func unknown(_ problem: KProblem, app: String) -> KAdvice {
        let title: String
        var steps: [String]
        var actions: [KFixAction] = []
        switch problem.area {
        case .install: title = "An app couldn't be installed"; steps = ["Download the .ipa again and try once more.", "Restart Kestrel OS."]
        case .signing: title = "Signing didn't work"; steps = ["Check that the certificate in Kestrel Sign says Ready.", "Try to sign it again."]; actions = [.openCertificates]
        case .openApp: title = "\(problem.app ?? "An app") couldn't open"; steps = ["Open it again.", "Sign it again."]; actions = [.openAppAgain, .signAgain]
        case .crash: title = "\(problem.app ?? "An app") crashed"; steps = ["Open it again."]; actions = [.openAppAgain]
        case .jit: title = "JIT didn't work"; steps = ["Check the list in Settings > JIT."]; actions = [.openJIT]
        case .store: title = "Kestrel Store had a problem"; steps = ["Refresh the source and try again."]; actions = [.openStore]
        case .tweak: title = "A tweak had a problem"; steps = ["Refresh the source in Perch and try again."]; actions = [.openTweaks]
        case .widget: title = "A widget had a problem"; steps = ["Remove the widget and add it again."]
        case .terminal: title = "A terminal command failed"; steps = ["Check the command for typing mistakes, then run it again."]
        case .windowsApp: title = "A Windows program had a problem"; steps = ["Close it and open it again."]
        case .update: title = "The update didn't work"; steps = ["Try again, or download the file from the release page and open it with SideStore."]; actions = [.openUpdate]
        case .signer: title = "The Home Screen signer had a problem"; steps = ["Check the setup list in Kestrel Sign > Home Screen."]; actions = [.openSigner]
        case .kestrel: title = "Kestrel OS had a problem"; steps = ["Close Kestrel OS and open it again."]
        case .other: title = "Something went wrong"; steps = ["Try again."]
        }
        if let fix = problem.fix, !fix.isEmpty { steps = [fix] }
        return KAdvice(title: title, what: "Kestrel OS has the error, but doesn't know this one.", cause: nil, steps: steps, actions: actions)
    }
}
