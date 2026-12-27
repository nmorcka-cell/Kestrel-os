import Foundation

// All names, addresses and numbers here are made up.

var failures = 0
func check(_ ok: Bool, _ what: String, _ got: String = "") {
    if ok { return }
    failures += 1
    print("FAILED: \(what)\(got.isEmpty ? "" : "\n   got: \(got)")")
}

// MARK: Private things are taken out

func clean(_ text: String, names: [String] = []) -> String {
    var redactor = KRedactor(names: names)
    return redactor.clean(text)
}

let hidden: [(String, String)] = [
    ("Signed in as sam.sample+dev@example.com today", "sam.sample"),
    ("password=hunter2hunter", "hunter2"),
    ("Password: \"my long pass\" was wrong", "long pass"),
    ("{\"accessToken\": \"abc.def.ghi\"}", "abc.def"),
    ("Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.e30.abc", "eyJ"),
    ("used ghp_abcdefghij0123456789abcdefghij012345", "ghp_abc"),
    ("used github_pat_11ABCDEFG0abcdefghij_klmnop", "11ABCDEFG0"),
    ("Your verification code is 123456", "123456"),
    ("two-factor code: 123 456", "123 456"),
    ("Apple Development: Sam Sample (A1B2C3D4E5) not found", "Sam"),
    ("iPhone Developer: sam@example.com (A1B2C3D4E5)", "sam"),
    ("UDID 00008132-001A2B3C4D5E6F70 isn't registered", "001A2B3C"),
    ("udid=0123456789abcdef0123456789abcdef01234567", "0123456789abcdef"),
    ("serial number: DMPXY12345Z9", "DMPXY"),
    ("ECID: 0x1A2B3C4D5E6F", "1A2B3C"),
    ("container 1B2C3D4E-1111-2222-3333-444455556666", "1B2C3D4E"),
    ("team A1B2C3D4E5 signed it", "A1B2C3D4E5"),
    ("team ABCDEFGHIJ signed it", "ABCDEFGHIJ"),
    ("app.reiko.zcontainer.A1B2C3D4E5", "A1B2C3D4E5"),
    ("GET https://sam:pw@files.example.com/u/sam/private/App.ipa?key=abc123#x", "abc123"),
    ("GET https://sam:pw@files.example.com/u/sam/private/App.ipa?key=abc123#x", "sam"),
    ("sidestore://install?url=https%3A%2F%2Fexample.com%2Fsecret", "secret"),
    ("/var/mobile/Containers/Data/Application/1B2C3D4E-1111-2222-3333-444455556666/Documents/Kestrel/Files/My Diary 2026.pdf couldn't be read", "Diary"),
    ("open file:///private/var/mobile/Containers/Shared/AppGroup/1B2C3D4E-1111-2222-3333-444455556666/Tax%20return.xlsx", "Tax"),
    ("/var/mobile/Containers/Data/Application/X/Documents/Letters to Grandma", "Grandma"),
    ("The file “Letter to Grandma.docx” couldn’t be opened", "Grandma"),
    ("“sam cert.p12” didn't open", "sam cert"),
    ("connected to 192.168.1.23:62078", "192.168"),
    ("peer 81.23.45.67 closed", "81.23"),
    ("peer fe80::1c2b:3d4e:5f60:7182%en0", "1c2b"),
    ("peer 2001:0db8:85a3:0000:0000:8a2e:0370:7334", "8a2e"),
    ("wifi a1:b2:c3:d4:e5:f6", "b2:c3"),
    ("call +1 (555) 010-9999", "555"),
    ("<key>x</key><data>\nQUJDREVGR0hJSktMTU5PUFFSU1RVVldYWVo=\n</data>", "QUJDREVG"),
    ("-----BEGIN PRIVATE KEY-----\nMIIB\n-----END PRIVATE KEY-----", "MIIB"),
    ("adi_pb: CgkIABCDabcd1234", "CgkI"),
    ("X-Apple-I-MD-M: abcd1234", "abcd1234"),
    ("dsid=1234567890", "1234567890"),
    ("blob 9f8e7d6c5b4a39281706f5e4d3c2b1a09f8e7d6c5b4a3928", "9f8e7d6c"),
    ("Opening Sam’s iPad", "Sam")
]
for (text, secret) in hidden {
    let result = clean(text, names: ["Sam", "Sam Sample"])
    check(!result.localizedCaseInsensitiveContains(secret), "should hide \(secret)", result)
}

let kept: [(String, String)] = [
    ("error 404", "404"),
    ("Error Domain=NSURLErrorDomain Code=-1009", "Code=-1009"),
    ("The Keychain didn't answer (-34018)", "-34018"),
    ("zContainer 2.0.0.71 on iPadOS 26.2", "2.0.0.71"),
    ("tunnel 10.7.0.1 refused", "10.7.0.1"),
    ("at 2026-12-27T16:31:39Z launch failed", "16:31:39"),
    ("dlopen(/var/containers/Bundle/Application/1B2C3D4E-1111-2222-3333-444455556666/LiveContainer.app/Frameworks/Foo.framework/Foo, 0x0109): code signature invalid", "Frameworks/Foo.framework/Foo"),
    ("/var/mobile/Containers/Data/Application/X/Documents/Applications/com.example.game.app/Game is not valid", "com.example.game.app/Game is not valid"),
    ("/var/mobile/Containers/Data/Application/X/Documents/Tweaks/Fix/Fix.dylib (no such file)", "Tweaks/Fix/Fix.dylib (no such file)"),
    ("Symbol not found: _$s10Foundation4DateV3nowACvgZ0123456789abcdefg", "_$s10Foundation4DateV3now"),
    ("“Delta.ipa” couldn’t be unpacked", "Delta.ipa"),
    ("GET https://apps.example.com/a/b/apps.json", "https://apps.example.com/…/apps.json"),
    ("com.rileytestut.Delta crashed", "com.rileytestut.Delta"),
    ("Kestrel OS 5.2 (build 58)", "5.2 (build 58)"),
    ("/usr/lib/swift/libswiftCore.dylib", "/usr/lib/swift/libswiftCore.dylib")
]
for (text, wanted) in kept {
    let result = clean(text, names: ["Sam"])
    check(result.contains(wanted), "should keep \(wanted)", result)
}
let two = clean("certificate team A1B2C3D4E5, Kestrel team Z9Y8X7W6V5, again A1B2C3D4E5")
check(two == "certificate team [team 1], Kestrel team [team 2], again [team 1]", "teams are told apart", two)

// MARK: Known errors get the right advice

func problem(_ area: KProblemArea, _ message: String, code: String = "X", app: String? = "Game", details: [String] = []) -> KProblem {
    var problem = KProblem(area: area, code: code, message: message)
    problem.app = app
    problem.details = details
    return problem
}
func title(_ area: KProblemArea, _ message: String, _ situation: KProblemGuide.Situation = .init()) -> String {
    KProblemGuide.advice(for: problem(area, message), in: situation).title
}
let known: [(KProblemArea, String, String)] = [
    (.store, "Download failed: The Internet connection appears to be offline.", "no internet"),
    (.store, "The download failed with error 404.", "isn't there"),
    (.store, "The download failed with error 403.", "said no"),
    (.store, "The source answered with error 503.", "site has a problem"),
    (.store, "Couldn't read this source: The data couldn’t be read because it isn’t in the correct format.", "didn't make sense"),
    (.store, "Download failed: A server with the specified hostname could not be found.", "doesn't exist"),
    (.store, "Download failed: An SSL error has occurred and a secure connection to the server cannot be made.", "security"),
    (.store, "Download failed: The request timed out.", "didn't answer"),
    (.store, "Game didn't download as an app. The source's link may be broken or need a sign-in.", "isn't an app"),
    (.install, "This isn't an IPA package (it may be a web page). Make sure you have the IPA file itself, then try again.", "isn't an app"),
    (.install, "The IPA couldn't be unpacked. The package may be damaged, or there may not be enough free space.", "enough space"),
    (.install, "Game is still encrypted by the App Store, so it can't be signed or opened here.", "locked by the App Store"),
    (.install, "Kestrel OS is installing another app. Try again once it’s done.", "busy"),
    (.signing, "There is no signing certificate. Add one under Certificates first.", "no certificate"),
    (.signing, "That password doesn't open this certificate. Check it and try again.", "password is wrong"),
    (.signing, "This certificate is from team A1B2C3D4E5, but Kestrel OS was signed by team Z9Y8X7W6V5.", "another team"),
    (.signing, "Sam has expired. iOS won't open apps signed with it.", "no longer works"),
    (.signing, "The Keychain didn't answer (-34018). Unlock your device and try again.", "Keychain"),
    (.openApp, "JIT-less mode is required since iOS 26, and it needs the certificate that signed this app. Open Kestrel Sign and add the certificate.", "no certificate"),
    (.openApp, "dlopen(Game, 0x0109): tried: 'Game' (code signature invalid in <X> (errno=1) sliceOffset=0x0)", "signature isn't right"),
    (.openApp, "dlopen(Game): code signature in <X> not valid for use in process: mapping process and mapped file (non-platform) have different Team IDs", "another team"),
    (.openApp, "dlopen(Game, 0x9): Library not loaded: @rpath/Thing.framework/Thing", "piece of the app is missing"),
    (.openApp, "dlopen(Game, 0x9): Symbol not found: _NewThing", "another iPadOS version"),
    (.openApp, "App bundle not found! Unable to read LCAppInfo.plist.", "can't find the app"),
    (.openApp, "JIT is required to run 32-bit apps.", "very old app"),
    (.openApp, "App returned from its main function with code 0.", "stopped right away"),
    (.openApp, "Bookmark resolution timed out. Is the data storage offline?", "data folder"),
    (.openApp, "JIT couldn't attach: Built-in JIT needs a helper extension that the 1 App ID version of Kestrel OS leaves out, so it can't run in this version.", "can't run in this version"),
    (.openApp, "JIT couldn't attach: There is no pairing file. Import one in Settings > JIT or in Kestrel Sign.", "pairing file"),
    (.openApp, "JIT is off. Turn on Built-in JIT in Settings > JIT, then open the app again.", "asks for JIT"),
    (.jit, "JIT couldn't attach to the app. Check that LocalDevVPN is connected and Developer Mode is on.", "iPad didn't answer"),
    (.update, "GitHub didn't accept the token (error 401).", "accept your token"),
    (.tweak, "Couldn't find a package list at this address. Check that it's a Cydia or Sileo repo.", "isn't a tweak source"),
    (.tweak, "Fix is built only for arm64e, which apps in Kestrel can't load.", "jailbreak"),
    (.signer, "The maximum number of App IDs has been reached.", "out of app IDs"),
    (.signer, "The entitlements couldn't be written into this app. Reset them on its Entitlements page to install it as it is.", "entitlements"),
    (.signer, "The anisette server didn't answer.", "anisette")
]
for (area, message, wanted) in known {
    let got = title(area, message)
    check(got.localizedCaseInsensitiveContains(wanted), "\(message.prefix(60)) -> \(wanted)", got)
}

// Unknown errors say so, and use what the part itself suggests.
var strange = problem(.terminal, "zorp 7 blip")
var advice = KProblemGuide.advice(for: strange)
check(advice.cause == nil && advice.what.contains("doesn't know"), "unknown errors say so", advice.what)
check(!advice.actions.contains(where: \.needsApp), "a terminal error offers no app fix")
strange.fix = "Type reset."
advice = KProblemGuide.advice(for: strange)
check(advice.steps == ["Type reset."], "a given fix is used", advice.steps.joined(separator: "|"))
strange.app = nil
strange.area = .openApp
advice = KProblemGuide.advice(for: strange)
check(advice.actions.isEmpty, "no app fixes without an app")
let noTweaks = KProblemGuide.advice(for: problem(.openApp, "Library not loaded: X"), in: .init(hasTweaks: false))
check(!noTweaks.actions.contains(.turnOffTweaks), "no tweak fix without tweaks")

// MARK: How runs ended

func run(_ kind: KEndedRun.Kind, _ phase: String, seconds: Double = 60, change: (inout KEndedRun) -> Void = { _ in }) -> KEndedRun {
    var run = KEndedRun(kind: kind, phase: phase)
    run.started = Date(timeIntervalSince1970: 1_000_000)
    run.phaseAt = run.started.addingTimeInterval(seconds)
    change(&run)
    return run
}
check(run(.app, "aside").problem(appName: "Game") == nil, "an app put aside is no problem")
check(run(.app, "leaving").problem(appName: "Game") == nil, "going home is no problem")
check(run(.app, "quit", seconds: 600).problem(appName: "Game") == nil, "an app that quits later is no problem")
check(run(.app, "quit", seconds: 3).problem(appName: "Game")?.code == "QUIT-EARLY", "an app that quits at once is")
check(run(.kestrel, "starting").problem(appName: nil) == nil, "Kestrel OS closed while starting isn't reported")
check(run(.app, "onScreen").problem(appName: "Game")?.code == "CLOSED-SUDDENLY", "closed while on screen")
check(run(.app, "onScreen") { $0.memoryWarning = $0.started }.problem(appName: "Game")?.code == "CLOSED-MEMORY", "low memory")
let opened = run(.app, "quit", seconds: 1).problem(appName: "Game", launchError: "Library not loaded: X")
check(opened?.code == "OPEN-FAILED" && opened?.area == .openApp, "a launch error is told as that")
let crashed = run(.app, "onScreen") { $0.signal = 11; $0.image = "Fix.dylib"; $0.imageOffset = 0x1234 }.problem(appName: "Game")!
check(crashed.code == "CRASH-SIGNAL-11", "a crash has its signal", crashed.code)
check(KProblemGuide.advice(for: crashed, in: .init(hasTweaks: true)).title.contains("tweak"), "a crash in a tweak blames the tweak")
check(!KProblemGuide.advice(for: crashed, in: .init(hasTweaks: false)).title.contains("tweak"), "and only when there are tweaks")
let system = run(.app, "onScreen") { $0.signal = 6; $0.image = "libsystem_kernel.dylib" }.problem(appName: "Game")!
check(!KProblemGuide.advice(for: system, in: .init(hasTweaks: true)).title.contains("tweak"), "a crash in a system library doesn't blame a tweak")
let own = run(.kestrel, "onScreen") { $0.signal = 5; $0.doing = "Using Notes" }.problem(appName: nil)!
check(own.area == .kestrel && own.doing == "Using Notes" && own.app == nil, "Kestrel OS's own crash")
check(KProblemGuide.advice(for: own).actions.isEmpty, "Kestrel OS's own crash offers no app fixes")
check(KEndedRun(["kind": "app", "phase": "onScreen", "signal": 6, "app": "x.app", "started": 5.0, "phaseAt": 9.0, "jit": true])?.hasJIT == true, "a record is read")
check(KEndedRun(["kind": "app", "phase": "onScreen", "signal": 6, "phaseAt": 9.0, "signalAt": 20.0])?.problem(appName: "Game")?.last == Date(timeIntervalSince1970: 20), "a crash has its own time")
check(KEndedRun(["kind": "?"]) == nil, "a broken record is skipped")

// MARK: The message

var sample = problem(.openApp, "dlopen(/var/mobile/Containers/Data/Application/1B2C3D4E-1111-2222-3333-444455556666/Documents/Applications/com.example.game.app/Game, 0x0109): tried: 'Game' (code signature invalid (errno=1))", code: "OPEN-FAILED")
sample.appVersion = "1.6"
sample.bundleID = "com.example.game"
sample.doing = "Using Game in Kestrel OS"
sample.first = Date(timeIntervalSince1970: 1_798_390_000)
sample.last = Date(timeIntervalSince1970: 1_798_393_600)
sample.count = 3
sample.details = ["JIT in that app: off"]
sample.log = ["2026-12-27T16:31:39Z [LCBootstrap] guest launch diag bundle=com.example.game cert=1 jitEnabled=0", "Signed in as sam@example.com"]
let setup = KChatbotMessage.Setup(kestrel: "Kestrel OS 5.2 (build 58)", device: "iPad Pro (iPad17,1)", system: "iPadOS 26.2", jit: "off", certificate: "ready, 5 days left", storage: "41 GB")
let sampleAdvice = KProblemGuide.advice(for: sample)
let message = KChatbotMessage.write(for: sample, advice: sampleAdvice, setup: setup, note: "I tapped it on the Home Screen", names: ["Sam"], timeZone: TimeZone(identifier: "America/New_York")!)
print("---- example ----\n\(message)\n---- \(message.count) characters ----")
for wanted in ["Game 1.6 (com.example.game)", "OPEN-FAILED", "code signature invalid", "iPad17,1", "iPadOS 26.2", "JIT: off", "5 days left", "3 times", "?", "jitEnabled=0"] {
    check(message.contains(wanted), "the message has \(wanted)")
}
check(!message.contains("sam@example.com") && !message.contains("1B2C3D4E"), "the message has nothing private")
var huge = sample
huge.message = String(repeating: "long error ", count: 900)
huge.log = (0..<200).map { "line \($0) failed " + String(repeating: "x", count: 300) }
huge.doing = String(repeating: "word ", count: 400)
let long = KChatbotMessage.write(for: huge, advice: sampleAdvice, setup: setup)
check(long.count <= KChatbotMessage.limit, "the message stays short", "\(long.count)")
check(long.hasSuffix("codes."), "a long message still ends with the question")

let lines = KLogLines.telling(in: "a ok\nb failed\nc fine\nd error=(null)\ne crash signal=6\nb failed\n")
check(lines == ["e crash signal=6", "b failed"], "log lines are picked", lines.joined(separator: "|"))

let dated = "2026-12-27T10:00:00Z a failed\n2026-12-27T12:00:00Z b failed\n[ZC] c failed\n"
let recent = KLogLines.telling(in: dated, since: ISO8601DateFormatter().date(from: "2026-12-27T11:00:00Z"))
check(recent == ["2026-12-27T12:00:00Z b failed", "[ZC] c failed"], "old log lines are left out", recent.joined(separator: "|"))
check(KProblemGuide.advice(for: problem(.other, "None", code: KProblem.noError)).title.contains("without an error"), "a described problem")

print(failures == 0 ? "All checks passed." : "\(failures) checks failed.")
exit(failures == 0 ? 0 : 1)
