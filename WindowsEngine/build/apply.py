#!/usr/bin/env python3
"""Turns a Madeira checkout into Casement: Kestrel's own screens, none of
Madeira's accounts, stores, reports or online lists, and no closed parts.

Usage: apply.py <madeira checkout> <WindowsEngine folder>
Every change must match the pinned source exactly once, or the script stops.
"""
import plistlib
import re
import shutil
import sys
from pathlib import Path

root, own = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
app = root / "app/Madeira"


def edit(path, changes):
    text = path.read_text()
    for old, new in changes:
        if text.count(old) != 1:
            sys.exit(f"{path.name}: expected one match, found {text.count(old)}: {old[:90]!r}")
        text = text.replace(old, new)
    path.write_text(text)


def new_body(path, start, body):
    """Replaces the braces' content of the one function or property that `start` opens."""
    text = path.read_text()
    if text.count(start) != 1 or not start.endswith("{"):
        sys.exit(f"{path.name}: expected one match, found {text.count(start)}: {start[:90]!r}")
    first = text.index(start) + len(start)
    depth, at = 1, first
    while depth:
        depth += {"{": 1, "}": -1}.get(text[at], 0)
        at += 1
    path.write_text(text[:first] + body + text[at - 1:])


# --- Kestrel's screens in place of Madeira's library ------------------------
for f in sorted((own / "Sources").glob("*.swift")):
    shutil.copy(f, app / f.name)

edit(app / "ContentView.swift", [
    ("""                    LibraryView(play: { playFromLibrary($0) }, enableJIT: enableJIT,
                                startDock: { startDock($0, compactPool: $1) })
""", "                    CasementHome(play: { playFromLibrary($0) })\n"),
    ('            .navigationTitle("Madeira")\n', '            .navigationTitle("Casement")\n'),
])

# Get Help would offer to write to Madeira's team, so Casement never offers it.
new_body(app / "GetHelpView.swift", """    private var asking: Bool {
        (center.offer != nil || center.fixAsk != nil || center.worksAsk != nil)
            && model.error == nil && model.current == nil && center.open == nil
    }

    func body(content: Content) -> some View {""", " content ")
edit(app / "GetHelpView.swift", [
    ("        let safe = (title ?? \"Madeira\").map {", "        let safe: [Character] = (title ?? \"Madeira\").map {"),
])
new_body(app / "RunStatus.swift", """struct StockJITBolt: View {
    let enableJIT: () -> Void
    @ObservedObject private var jit = LibraryJITState.shared
    @ObservedObject private var starter = NewLookJITStart.shared
    @State private var memory: Bool?
    var body: some View {""", " EmptyView() ")

# --- Nothing is sent to or fetched from Madeira's servers -------------------
keep = ("LaunchLogs.libraryShown()", "if ExternalDrives.launchAsync", "GamepadInput.shared.start()",
        "HardwareInput.shared.start()", "LogTrail.install()")
swift = (app / "MadeiraApp.swift").read_text()
start = swift.index("                .onAppear {\n                    LaunchLogs.libraryShown()")
end = swift.index("                // madeira://jit-network/", start)
block = swift[start:end].splitlines(keepends=True)
kept = [l for l in block if l.strip().startswith((".onAppear {", "}")) or any(l.strip().startswith(k) for k in keep)]
for k in keep:
    if not any(l.strip().startswith(k) for l in kept):
        sys.exit(f"MadeiraApp.swift: {k} is gone")
swift = swift[:start] + "".join(kept) + swift[end:]
(app / "MadeiraApp.swift").write_text(swift)
edit(app / "MadeiraApp.swift", [
    ("        KillList.apply()\n", "        Casement.applySettings()\n"),
    ("                    if DiscordLink.shared.handle(url) { return }", "                    // (Casement) no Discord link"),
    # iOS 27's own way to a TV screen; the SDK used here is iOS 26.
    ("""        let cfg = UISceneConfiguration(name: "External Display", sessionRole: .windowExternalDisplayNonInteractive)
        cfg.delegateClass = ExternalDisplaySceneDelegate.self
        registration = vc.registerSceneAccessory(UISceneAccessory.externalNonInteractive(sceneConfiguration: cfg))
        LogStore.shared.log("[display] TV accessory registered (iOS 27)")
""", "        _ = vc\n"),
])
servers = 0
for f in app.glob("*.swift"):
    text = f.read_text()
    new = text.replace("https://madeira-get-help.camhocnote4.workers.dev", "https://localhost.invalid")
    if new != text:
        servers += 1
        f.write_text(new)
if servers < 2:
    sys.exit("Madeira's server address was not found where expected")

# --- Names people see -------------------------------------------------------
edit(app / "Library.swift", [
    ('    Bundle.main.localizedString(forKey: text, value: text, table: "Localizable")\n',
     '    casementWords(Bundle.main.localizedString(forKey: text, value: text, table: "Localizable"))\n'),
    ("func L(_ text: String) -> String {\n",
     "/// The app's own name in the engine's messages (\"Madeira Dock\" is a part's name and stays).\n"
     "func casementWords(_ text: String) -> String {\n"
     "    text.replacingOccurrences(of: \"Madeira Dock\", with: \"\\u{1}\").replacingOccurrences(of: \"Madeira\", with: \"Casement\")\n"
     "        .replacingOccurrences(of: \"\\u{1}\", with: \"Madeira Dock\")\n"
     "}\n"
     "func L(_ text: String) -> String {\n"),
])
shown = re.compile(r'((?:Text|Button|Label|\.alert)\(")([^"\\]*Madeira[^"\\]*)(")')
for name in ("ContentView.swift", "Library.swift"):
    path = app / name
    path.write_text(shown.sub(lambda m: m[1] + re.sub(r"Madeira(?! Dock)", "Casement", m[2]) + m[3], path.read_text()))
edit(app / "ContentView.swift", [
    ('? "Ready to Start" : "Restart Madeira"', '? "Ready to Start" : "Restart Casement"'),
])

# --- Info.plist -------------------------------------------------------------
info_path = app / "Info.plist"
info = plistlib.loads(info_path.read_bytes())
info["CFBundleDisplayName"] = "Casement"
for key in ("CFBundleDocumentTypes", "UTExportedTypeDeclarations", "NSBonjourServices",
            "MadeiraSigningAccountVersion", "NSPhotoLibraryAddUsageDescription", "LSApplicationQueriesSchemes"):
    info.pop(key, None)
info["CFBundleURLTypes"] = [{"CFBundleURLName": "$(PRODUCT_BUNDLE_IDENTIFIER)", "CFBundleURLSchemes": ["casement"]}]
info["LSApplicationCategoryType"] = "public.app-category.utilities"
info["NSBluetoothAlwaysUsageDescription"] = "Casement reads the side buttons of a Bluetooth mouse, so Windows programs can use them."
info["NSLocalNetworkUsageDescription"] = "Windows programs you run may use your local network."
info["NSPhotoLibraryAddUsageDescription"] = "Casement saves the screenshots you take to your photo library."
info["UISupportedInterfaceOrientations~ipad"] = ["UIInterfaceOrientationPortrait", "UIInterfaceOrientationPortraitUpsideDown",
                                                 "UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
info_path.write_bytes(plistlib.dumps(info))
shutil.copy(own / "Icon/AppIcon-1024.png", app / "Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")

# --- The Xcode project: our files in, the extensions and their parts out -----
pbx = root / "app/Madeira.xcodeproj/project.pbxproj"
text = pbx.read_text()
sources = sorted(f.name for f in (own / "Sources").glob("*.swift"))
for n, name in enumerate(sources):
    ref, build = f"CA5E0000000000000000{n:04X}", f"CA5E0000000000000001{n:04X}"
    for anchor, line in (
        ("\t\tA1000400 /* Library.swift in Sources */ = {", f"\t\t{build} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {ref} /* {name} */; }};\n"),
        ("\t\tA2000400 /* Library.swift */ = {", f"\t\t{ref} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = \"<group>\"; }};\n"),
        ("\t\t\t\tA2000400 /* Library.swift */,\n", f"\t\t\t\t{ref} /* {name} */,\n"),
        ("\t\t\t\tA1000400 /* Library.swift in Sources */,\n", f"\t\t\t\t{build} /* {name} in Sources */,\n"),
    ):
        if text.count(anchor) != 1:
            sys.exit(f"project.pbxproj: {anchor!r} found {text.count(anchor)} times")
        text = text.replace(anchor, line + anchor)
target = re.search(r"/\* Madeira \*/ = \{\n\t\t\tisa = PBXNativeTarget;.*?\n\t\t\};\n", text, re.S)
if not target:
    sys.exit("project.pbxproj: the app target was not found")
block = target[0]
for phase in ("Embed JIT Helper", "Embed StikJIT", "Embed Foundation Extensions"):
    block, n = re.subn(r"\t\t\t\t[0-9A-F]+ /\* " + phase + r" \*/,\n", "", block)
    if n != 1:
        sys.exit(f"project.pbxproj: phase {phase} matched {n} times")
block, n = re.subn(r"dependencies = \(\n.*?\t\t\t\);", "dependencies = (\n\t\t\t);", block, flags=re.S)
if n != 1:
    sys.exit("project.pbxproj: dependencies not found")
text = text[:target.start()] + block + text[target.end():]
# A guide for Madeira's own support channel.
text, n = re.subn(r"\t\t\t\tB100CA02 /\* Give-to-Claude[^\n]*\n", "", text)
if n != 1:
    sys.exit(f"project.pbxproj: the support guide matched {n} times")
pbx.write_text(text)

# --- Parts that are left out ------------------------------------------------
# Microsoft's runtime is not included; the engine expects its folder.
vc = app / "x86_64-vcruntime"
vc.mkdir(exist_ok=True)
(vc / "README.txt").write_text("Microsoft's Visual C++ runtime is not included. Casement's Extra parts page gets it from Microsoft.\n")
for closed in ("d3d12/libmetalirconverter.dylib", "d3d12/dxil.dll", "arm64ec-windows/dxil.dll"):
    (app / closed).unlink(missing_ok=True)
print("Casement: changes applied")
