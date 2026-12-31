// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI
import UniformTypeIdentifiers
import CoreText

/// Kestrel Studio: Kestrel OS's own theming engine. It applies icon packs
/// (pictures named by bundle ID or Kestrel app name), custom fonts and look
/// settings that the person imports. Kestrel ships no theme of anyone else's.
enum KStudio {
    static let shapeKey = "studio.iconShape"
    static let revisionKey = "studio.revision"
    static let fontKey = "studio.fontName"
    static let fontScaleKey = "studio.fontScale"
    static let labelsKey = "studio.hideLabels"
    static let dockStyleKey = "studio.dockStyle"
    static let packNameKey = "studio.packName"

    static var root: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url = docs.appendingPathComponent("Kestrel/Studio", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var iconsFolder: URL { folder("Icons") }
    static var fontsFolder: URL { folder("Fonts") }

    private static func folder(_ name: String) -> URL {
        let url = root.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    nonisolated(unsafe) private static var cache: [String: UIImage] = [:]
    nonisolated(unsafe) private static var cacheRevision = -1

    /// The pack's picture for a bundle ID or Kestrel app id, if any.
    private static func safeIconKey(_ key: String) -> Bool {
        !key.isEmpty && key.utf8.count <= 255 && !key.hasPrefix(".") && !key.contains("/") && !key.contains("\\") &&
        key.rangeOfCharacter(from: .controlCharacters) == nil
    }

    static func iconImage(for key: String, revision: Int) -> UIImage? {
        guard safeIconKey(key) else { return nil }
        if revision != cacheRevision {
            cache.removeAll()
            cacheRevision = revision
        }
        let lower = key.lowercased()
        if let hit = cache[lower] { return hit }
        let url = iconsFolder.appendingPathComponent(lower + ".png")
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache[lower] = image
        return image
    }

    static func bump() {
        let d = UserDefaults.standard
        d.set(d.integer(forKey: revisionKey) + 1, forKey: revisionKey)
    }

    /// The key a theme file stands for: "com.example.app-large@2x.png" and
    /// "com.example.app.png" both give "com.example.app".
    static func key(fromFileName name: String) -> String {
        var base = (name as NSString).deletingPathExtension.lowercased()
        for suffix in ["@3x", "@2x", "-large", "-small", "~ipad", "~iphone", "_large", "-60", "-76", "-83.5"] {
            if base.hasSuffix(suffix) { base = String(base.dropLast(suffix.count)) }
        }
        for suffix in ["@3x", "@2x"] where base.hasSuffix(suffix) {
            base = String(base.dropLast(suffix.count))
        }
        return base
    }

    /// Imports every PNG in a folder (and its subfolders, which covers theme
    /// folders with an IconBundles folder inside). Kestrel app names like
    /// "music.png" or "Music.png" work too. Returns how many were added.
    static func importPack(folder: URL) -> Int {
        let accessed = folder.startAccessingSecurityScopedResource()
        defer { if accessed { folder.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        guard let walker = fm.enumerator(at: folder, includingPropertiesForKeys: nil) else { return 0 }
        var count = 0
        let names = Dictionary(uniqueKeysWithValues: kestrelAppNames.map { ($0.name.lowercased(), $0.id) })
        for case let file as URL in walker where file.pathExtension.lowercased() == "png" {
            var key = key(fromFileName: file.lastPathComponent)
            if let id = names[key] { key = id }
            guard safeIconKey(key) else { continue }
            let target = iconsFolder.appendingPathComponent(key + ".png")
            try? fm.removeItem(at: target)
            if (try? fm.copyItem(at: file, to: target)) != nil { count += 1 }
        }
        UserDefaults.standard.set(folder.lastPathComponent, forKey: packNameKey)
        bump()
        return count
    }

    /// Sets one app's icon from a picture.
    static func setIcon(_ data: Data, for key: String) -> Bool {
        guard safeIconKey(key) else { return false }
        guard let image = UIImage(data: data), let png = image.pngData() else { return false }
        let target = iconsFolder.appendingPathComponent(key.lowercased() + ".png")
        let ok = (try? png.write(to: target, options: .atomic)) != nil
        bump()
        return ok
    }

    static func removeIcon(for key: String) {
        guard safeIconKey(key) else { return }
        try? FileManager.default.removeItem(at: iconsFolder.appendingPathComponent(key.lowercased() + ".png"))
        bump()
    }

    static func clearIcons() {
        try? FileManager.default.removeItem(at: iconsFolder)
        UserDefaults.standard.removeObject(forKey: packNameKey)
        bump()
    }

    static var iconCount: Int {
        (try? FileManager.default.contentsOfDirectory(atPath: iconsFolder.path).filter { $0.hasSuffix(".png") }.count) ?? 0
    }

    // MARK: Fonts

    /// Copies a font in and registers it. Returns its PostScript names.
    static func importFont(_ url: URL) -> [String] {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let target = fontsFolder.appendingPathComponent(url.lastPathComponent)
        try? FileManager.default.removeItem(at: target)
        guard (try? FileManager.default.copyItem(at: url, to: target)) != nil else { return [] }
        return register(target)
    }

    @discardableResult
    static func register(_ url: URL) -> [String] {
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        guard let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] else { return [] }
        return descriptors.compactMap { CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String }
    }

    /// Registers every imported font. Called once at launch.
    static func registerAll() {
        let files = (try? FileManager.default.contentsOfDirectory(at: fontsFolder, includingPropertiesForKeys: nil)) ?? []
        for file in files where ["ttf", "otf", "ttc"].contains(file.pathExtension.lowercased()) {
            register(file)
        }
    }

    static var importedFonts: [String] {
        let files = (try? FileManager.default.contentsOfDirectory(at: fontsFolder, includingPropertiesForKeys: nil)) ?? []
        return files.flatMap { file -> [String] in
            guard let d = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] else { return [] }
            return d.compactMap { CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String }
        }
    }

    static var kestrelAppNames: [(id: String, name: String)] {
        if #available(iOS 26.0, *) {
            return AppID.allCases.map { ($0.rawValue, $0.name) }
        }
        return []
    }
}

/// Applies the Studio font to Kestrel views that use the standard text style.
@available(iOS 26.0, *)
struct KStudioFont: ViewModifier {
    @AppStorage(KStudio.fontKey) private var fontName = ""
    @AppStorage(KStudio.fontScaleKey) private var scale = 1.0

    func body(content: Content) -> some View {
        if fontName.isEmpty {
            content
        } else {
            content.font(.custom(fontName, size: 17 * scale, relativeTo: .body))
        }
    }
}

/// Settings > Kestrel Studio.
@available(iOS 26.0, *)
struct KStudioPage: View {
    @AppStorage(KStudio.shapeKey) private var shape = 0
    @AppStorage(KStudio.fontKey) private var fontName = ""
    @AppStorage(KStudio.fontScaleKey) private var fontScale = 1.0
    @AppStorage(KStudio.labelsKey) private var hideLabels = false
    @AppStorage(KStudio.packNameKey) private var packName = ""
    @AppStorage(KStudio.revisionKey) private var revision = 0
    @AppStorage(SettingsKey.iconStyle) private var iconStyle = 0
    @State private var importingPack = false
    @State private var importingFont = false
    @State private var importingIcon: String?
    @State private var pickingIcon = false
    @State private var message: String?
    @State private var fonts = KStudio.importedFonts

    var body: some View {
        KThemeGallery()

        Section {
            HStack(spacing: 14) {
                ForEach([AppID.music, .notes, .photos, .settings], id: \.self) { app in
                    AppIcon(app: app, size: 54)
                }
            }
            .padding(.vertical, 4)
            .id(revision)
        } footer: {
            Text("Fine-tune the icons and fonts below. These changes show right away.")
        }

        Section("Icons") {
            Picker("Style", selection: $iconStyle) {
                ForEach(IconStyle.allCases) { Text($0.name).tag($0.rawValue) }
            }
            Picker("Shape", selection: $shape) {
                ForEach(KIconShape.names.indices, id: \.self) { Text(KIconShape.names[$0]).tag($0) }
            }
            Button { importingPack = true } label: { Label("Import Icon Pack Folder", systemImage: "square.grid.3x3.square") }
            Button { pickingIcon = true } label: { Label("Change One App's Icon", systemImage: "app.badge") }
            LabeledContent("Icons in use", value: KStudio.iconCount == 0 ? "None" : "\(KStudio.iconCount)" + (packName.isEmpty ? "" : " from \(packName)"))
            if KStudio.iconCount > 0 {
                Button("Remove All Custom Icons", role: .destructive) {
                    KStudio.clearIcons()
                    message = "Custom icons removed."
                }
            }
        }

        Section {
            Picker("Font", selection: $fontName) {
                Text("System").tag("")
                ForEach(fonts, id: \.self) { Text($0).tag($0) }
            }
            if !fontName.isEmpty {
                Text("The quick brown kestrel jumps.").font(.custom(fontName, size: 20))
            }
            HStack {
                Text("Size")
                Slider(value: $fontScale, in: 0.8...1.4, step: 0.05)
            }
            Button { importingFont = true } label: { Label("Import a Font (.ttf or .otf)", systemImage: "textformat") }
        } header: {
            Text("Fonts")
        } footer: {
            Text("A font you pick is used for Kestrel's text that uses the standard size. Bold titles and small captions keep their own fonts.")
        }

        Section("Layout") {
            Toggle("Hide Icon Names on Kestrel Apps", isOn: $hideLabels)
        }
        .fileImporter(isPresented: $importingPack, allowedContentTypes: [.folder]) { result in
            guard case .success(let url) = result else { return }
            let count = KStudio.importPack(folder: url)
            message = count == 0 ? "No PNG icons found in that folder. Name each picture after an app's bundle ID (like com.example.app.png) or a Kestrel app's name (like Music.png)." : "Added \(count) icons."
        }
        .fileImporter(isPresented: $importingFont, allowedContentTypes: [.font, UTType(filenameExtension: "ttf") ?? .data, UTType(filenameExtension: "otf") ?? .data]) { result in
            guard case .success(let url) = result else { return }
            let names = KStudio.importFont(url)
            fonts = KStudio.importedFonts
            if let first = names.first {
                fontName = first
                message = "Added \(names.joined(separator: ", "))."
            } else {
                message = "That file isn't a font Kestrel OS can read."
            }
        }
        .sheet(isPresented: $pickingIcon) {
            KStudioIconPicker()
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }
}

/// Picks an app (Kestrel or installed) and a picture for its icon.
@available(iOS 26.0, *)
struct KStudioIconPicker: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var shared = DataManager.shared.model
    @State private var target: String?
    @State private var importing = false

    var body: some View {
        NavigationStack {
            List {
                Section("Kestrel Apps") {
                    ForEach(AppID.allCases, id: \.self) { app in
                        row(title: app.name, key: app.rawValue)
                    }
                }
                Section("Installed Apps") {
                    ForEach(shared.apps, id: \.self) { app in
                        row(title: app.appInfo.displayName() ?? "App", key: app.appInfo.bundleIdentifier() ?? "")
                    }
                }
            }
            .navigationTitle("Change an Icon")
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
                guard case .success(let url) = result, let key = target else { return }
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) { _ = KStudio.setIcon(data, for: key) }
            }
        }
    }

    private func row(title: String, key: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            if KStudio.iconImage(for: key, revision: UserDefaults.standard.integer(forKey: KStudio.revisionKey)) != nil {
                Button("Reset") { KStudio.removeIcon(for: key) }.buttonStyle(.borderless)
            }
            Button("Pick Picture") {
                target = key
                importing = true
            }
            .buttonStyle(.borderless)
        }
    }
}

/// A guest app's icon from an icon pack, drawn over its own icon.
@available(iOS 26.0, *)
struct KStudioGuestIcon: View {
    let bundleID: String
    let size: Double
    @AppStorage(KStudio.revisionKey) private var revision = 0
    @AppStorage(KStudio.shapeKey) private var shape = 0

    var body: some View {
        if let image = KStudio.iconImage(for: bundleID, revision: revision) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(KIconShape(choice: shape))
                .allowsHitTesting(false)
        }
    }
}
