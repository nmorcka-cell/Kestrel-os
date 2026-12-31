// Modified for Kestrel OS V2.1 on 2026-12-31.
// Kestrel OS V2 • 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import Foundation

func check(_ ok: @autoclosure () -> Bool, _ what: String) {
    guard ok() else { fatalError(what) }
}

let blue: UInt32 = 0x2441E3FF
for n in [16, 32, 64] {
    var g = PixelGrid(side: n)
    check(g.blank, "blank canvas")
    g.stroke(from: 0, to: n * n - 1, color: blue, mirror: true)
    check(g.cells.filter { $0 == blue }.count == 2 * n, "mirrored diagonal")
    g.stroke(from: n * n - 1, to: 0, color: 0, mirror: true)
    check(g.blank, "erase")
    g.stroke(from: 1, to: n * (n - 1) + 1, color: blue, mirror: false)
    g.fill(at: 0, color: 1)
    check(g.cells.filter { $0 == 1 }.count == n, "fill must stay on the left")
    check(g.cells[n - 1] == 0, "adjacent rows must not wrap")
    g.fill(at: 0, color: 1)
    check(g.rotated().rotated().rotated().rotated() == g, "four quarter turns")
    let saved = try JSONEncoder().encode(g)
    let decoded = try JSONDecoder().decode(PixelGrid.self, from: saved)
    check(g == decoded, "restore exact drawing")
    var invalid = g
    invalid.stroke(from: -1, to: 0, color: 1, mirror: true)
    invalid.fill(at: n * n, color: 1)
    check(invalid == g, "ignore outside touches")
    invalid.fill(at: n - 1, color: blue)
    check(invalid.cells.filter { $0 == blue }.count == n * (n - 1), "large fill")
}
let broken = Data(#"{"side":16,"cells":[0]}"#.utf8)
check((try? JSONDecoder().decode(PixelGrid.self, from: broken)) == nil, "damaged file")
print("Pixel grid tests passed")
check(KWebPin.normalize(" example.org/a?b=2#here ") == "https://example.org/a?b=2#here", "link path, query and fragment")
check(KWebPin.normalize("HTTPS://example.org") == "https://example.org", "uppercase HTTPS")
for bad in ["", "words only", "http://example.org", "example..org", "data:text/plain,x", "file:///tmp/example.org",
            "https://name@example.org", "javascript:alert(1)", "//example.org", "https://", "https://example.org:99999"] {
    check(KWebPin.normalize(bad) == nil, "invalid link accepted: " + bad)
}
let suite = "test." + UUID().uuidString
let d = UserDefaults(suiteName: suite)!
defer { d.removePersistentDomain(forName: suite) }
let pin = KWebPin(id: UUID(), title: "Site", address: "https://example.org", symbol: "globe", ink: "Sky")
var empty = pin
empty.title = ""
d.set(try JSONEncoder().encode([empty, pin, pin]), forKey: KWebPin.key)
check(KWebPin.all(in: d) == [pin], "filter invalid and duplicate pins")
check(KWebPin.all(in: d).first?.homeID == pin.homeID, "stable home layout identifier")
print("Web pin tests passed")

// V2.1 packaging and safety checks use synthetic metadata only.
check(KV2Rules.validBundleID("org.example-app.Sketch"), "normal bundle ID")
for id in ["", "single", ".org.name", "org..app", "org.end.", "com.trail-", "com.a/b", "org.bad_id", "org.❄️", "org." + String(repeating: "a", count: 252)] {
    check(!KV2Rules.validBundleID(id), "invalid ID \(id)")
}
check(KV2Rules.isHost("COM.KESTRELOS.APP", signedID: nil), "reserved host")
check(KV2Rules.isHost("com.kestrelos.app.TEAM", signedID: "com.kestrelos.app.TEAM"), "signed host")
check(KV2Rules.validName("Pixel Studio ✨") && !KV2Rules.validName("bad\nname"), "names")
let oldExpiry = Date(timeIntervalSince1970: 1_000)
let later = oldExpiry.addingTimeInterval(7 * 86400)
func renewed(_ end: Date?, team: String = "TEAM", app: String = "host") -> Bool {
    KV2Rules.renewed(previous: oldExpiry, current: end, previousTeam: "TEAM", currentTeam: team, previousID: "host", currentID: app)
}
check(renewed(later), "renewed provisioning profile")
check(!renewed(oldExpiry) && !renewed(nil) && !renewed(later, team: "OTHER") && !renewed(later, app: "guest"), "false renewals")
let hostBuild = ["CFBundleIdentifier": "com.kestrelos.app", "CFBundleExecutable": "LiveContainer", "KestrelRevision": "abc", "KestrelEdition": "jit"]
check(KV2Rules.matchesBuild(hostBuild, build: "abc", edition: "jit"), "same build")
check(!KV2Rules.matchesBuild(hostBuild, build: "abd", edition: "jit") && !KV2Rules.matchesBuild(hostBuild, build: "abc", edition: "standard"), "mixed editions")
let synthetic: [String: Any] = ["private_key": Data([1]), "public_key": Data([2]), "identifier": "example"]
check(KV2Rules.pairingType(synthetic) == "remote", "recognize key fields")
check(KV2Rules.pairingType(["private_key": "", "public_key": "s", "identifier": "e"]) == nil, "empty fields")
check(KV2Rules.pairingType(["HostID": "test", "DeviceCertificate": "test", "HostPrivateKey": "test"]) == "lockdown", "lockdown")
print("Identity, pairing structure and profile checks passed")
let repo = URL(string: "https://example.org/feed/apps.json")!
for scheme in ["altstore","sidestore"] {
    check(KRepositoryURL.source(scheme + "://source?url=https%3A%2F%2Fexample.org%2Ffeed%2Fapps.json") == repo, "wrapped feed")
}
check(KRepositoryURL.source(" Example.org/feed/apps.json#head ") == repo, "normalize feed")
for address in ["http://example.org", "file:///x", "sidestore://install?url=https://example.org", "https://name:pass@example.org", "altstore://source?url=file:///x"] {
    check(KRepositoryURL.source(address) == nil, "unsafe source " + address)
}
let sample = Data(#"""
{"name":"My apps","apps":[
 {"name":"One","bundleIdentifier":"com.example.one","developerName":"Sky Systems","versions":[{"version":"3","downloadURL":"./one.ipa","size":"1200","sha256":"AABBAABBAABBAABBAABBAABBAABBAABBAABBAABBAABBAABBAABBAABBAABBAABB"},{"version":"2","downloadURL":"/old.ipa"}]},
 {"name":"Two","version":"1.0","downloadURL":"https://example.org/two.ipa"},
 {"name":"Wrong","downloadURL":"file:///bad.ipa"},
 {"name":"Malformed","downloadURL":"/fake.ipa","sha256":"1234"},
 {"name":"One again","bundleIdentifier":"com.example.one","downloadURL":"https://example.org/other.ipa"},null
]}
"""#.utf8)
let feed = try KSourceFile(data: sample, base: repo)
check(feed.apps.count == 2 && feed.skipped == 4, "mixed legacy and modern feed")
var entry = feed.apps[0]
check(entry.matches("SKY") && entry.matches("example.one") && !entry.matches("Two"), "developer search")
check(entry.chosen.size == 1200 && entry.chosen.sha256 == String(repeating: "aabb", count: 16), "version metadata")
check(entry.latestURL?.absoluteString == "https://example.org/feed/one.ipa", "relative URL")
entry.index = 1
check(entry.latestURL?.absoluteString == "https://example.org/old.ipa" && entry.latestVersion == "2", "version picker")
check((try? KSourceFile(data: Data("{}".utf8), base: repo)) == nil, "invalid feed")
print("Kestrel Store repository checks passed")
