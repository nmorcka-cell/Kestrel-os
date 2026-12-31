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
