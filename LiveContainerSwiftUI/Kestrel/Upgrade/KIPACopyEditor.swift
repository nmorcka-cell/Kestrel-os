// Modified for Kestrel OS V2.1 on 2026-12-31.
// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers

@available(iOS 26.0, *)
struct KIPACopyEditor: View {
    let ipa: KIPA
    @State private var title: String
    @State private var identifier: String
    @State private var icon: Data?
    @State private var picking = false
    @State private var busy = false
    @State private var notice: String?
    @State private var saved = false
    @Environment(\.dismiss) private var dismiss

    init(ipa: KIPA) {
        self.ipa = ipa
        _title = State(initialValue: ipa.name)
        _identifier = State(initialValue: ipa.bundleID)
    }

    private var name: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var idText: String { identifier.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var valid: Bool {
        KV2Rules.validName(name) && KV2Rules.validBundleID(idText) &&
        !KV2Rules.isHost(idText, signedID: Bundle.main.bundleIdentifier) &&
        (name != ipa.name || idText != ipa.bundleID || icon != nil)
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 18) {
                    if let icon, let image = UIImage(data: icon) {
                        Image(uiImage: image).resizable().frame(width: 72, height: 72)
                            .clipShape(.rect(cornerRadius: 16))
                    } else { KIPAIcon(ipa: ipa, size: 72) }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(name).font(.headline)
                        Button("Choose Icon", systemImage: "photo") { picking = true }.buttonStyle(.glass)
                        if icon != nil { Button("Use Original") { icon = nil }.buttonStyle(.borderless) }
                    }
                }
                TextField("Display name", text: $title).autocorrectionDisabled()
                TextField("com.example.app", text: $identifier)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
            } header: { Text("New copy") } footer: {
                Text("Changing the bundle ID creates a different app identity. Existing logins, purchases and data may stay with the old ID. Apps with extensions keep their original ID.")
            }
            Section {
                Button(action: makeCopy) {
                    HStack { if busy { ProgressView() }; Text(busy ? "Preparing…" : "Save Copy to Apps") }
                        .frame(maxWidth: .infinity)
                }.buttonStyle(.glassProminent).disabled(!valid || busy)
            } footer: {
                Text("The source file stays intact. Choose the new copy in Kestrel Sign to sign and install it. Apps that supply catalog or localized icons may continue to show their original artwork.")
            }
        }
        .disabled(busy)
        .navigationTitle("Edit a Copy")
        .fileImporter(isPresented: $picking, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else { return }
            do { icon = try KIconImport.png(url) } catch { notice = error.localizedDescription }
        }
        .alert(saved ? "Copy saved" : "Edit IPA", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button("OK") { if saved { dismiss() } }
        } message: { Text(notice ?? "") }
    }

    private func makeCopy() {
        let source = ipa.url, newID = idText, newName = name
        guard valid, !busy else { return }
        busy = true
        let pngs = icon.flatMap { UIImage(data: $0) }.map(Self.icons) ?? [:]
        let target = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".ipa")
        Task {
            defer { busy = false; try? FileManager.default.removeItem(at: target) }
            do {
                try await Task.detached(priority: .userInitiated) {
                    try KEntitlements.writeCopy(source, to: target, name: newName, id: newID, images: pngs)
                }.value
                let errors = await KIPALibrary.shared.add([target], keepingOriginal: true)
                guard errors.isEmpty else { notice = errors.joined(separator: "\n"); return }
                saved = true
                notice = "\(newName) is ready in the Apps tab. Open the copy to choose its install destination."
            } catch { notice = error.localizedDescription }
        }
    }

    private static func icons(_ image: UIImage) -> [String: Data] {
        var output: [String: Data] = [:]
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        for (key, pixels) in ["60@2x": 120, "60@3x": 180, "76~ipad": 76, "76@2x~ipad": 152, "83.5@2x~ipad": 167] {
            let frame = CGRect(x: 0, y: 0, width: pixels, height: pixels)
            output["KestrelCustom" + key + ".png"] = UIGraphicsImageRenderer(size: frame.size, format: format).pngData { ctx in
                UIColor.white.setFill()
                ctx.fill(frame)
                image.draw(in: frame)
            }
        }
        return output
    }
}

@available(iOS 26.0, *)
extension KEntitlements {
    static func writeCopy(_ source: URL, to target: URL, name: String, id: String, images: [String: Data]) throws {
        try unpacked(source) { app, info, program in
            let fm = FileManager.default
            guard KV2Rules.validName(name), KV2Rules.validBundleID(id),
                  !KV2Rules.isHost(id, signedID: Bundle.main.bundleIdentifier),
                  let oldID = info["CFBundleIdentifier"] as? String,
                  !KV2Rules.isHost(oldID, signedID: Bundle.main.bundleIdentifier),
                  (try? app.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == false else {
                throw KStoreDownload.Problem("Choose a valid guest app name and a unique bundle ID.")
            }
            if id != oldID {
                for folder in ["PlugIns", "Extensions", "Watch", "AppClips"] {
                    if fm.fileExists(atPath: app.appendingPathComponent(folder).path) {
                        throw KStoreDownload.Problem("Keep this app’s original bundle ID. It contains nested targets.")
                    }
                }
            }
            var updated = info
            updated["CFBundleDisplayName"] = name
            updated["CFBundleIdentifier"] = id
            if !images.isEmpty {
                for (file, bytes) in images {
                    guard !file.contains("/"), file.hasPrefix("KestrelCustom"), file.hasSuffix(".png") else { throw KSignError.notIPA }
                    try bytes.write(to: app.appendingPathComponent(file), options: .atomic)
                }
                updated.removeValue(forKey: "CFBundleIconName")
                updated.removeValue(forKey: "CFBundleIconFile")
                updated["CFBundleIconFiles"] = ["KestrelCustom60"]
                updated["CFBundleIconFiles~ipad"] = ["KestrelCustom76", "KestrelCustom83.5"]
                updated["CFBundleIcons"] = ["CFBundlePrimaryIcon": ["CFBundleIconFiles": ["KestrelCustom60"]]]
                updated["CFBundleIcons~ipad"] = ["CFBundlePrimaryIcon": ["CFBundleIconFiles": ["KestrelCustom76", "KestrelCustom83.5"]]]
            }
            let plist = try PropertyListSerialization.data(fromPropertyList: updated, format: .binary, options: 0)
            try plist.write(to: app.appendingPathComponent("Info.plist"), options: .atomic)
            try PerchArchive.packApp(atPath: app.path, toIPA: target.path)
        }
    }
}
