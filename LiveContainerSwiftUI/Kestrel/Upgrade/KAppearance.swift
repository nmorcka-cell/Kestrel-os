// Modified for Kestrel OS V2.1 on 2026-12-31.
// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import ImageIO

extension LCAppModel {
    private var kestrelLabelKey: String {
        "kestrel.guest.label." + (appInfo.relativeBundlePath ?? bundleIdentifier)
    }

    var kestrelLabel: String? { UserDefaults.standard.string(forKey: kestrelLabelKey) }

    @MainActor func labelInKestrel(_ name: String?) {
        if let name { UserDefaults.standard.set(name, forKey: kestrelLabelKey) }
        else { UserDefaults.standard.removeObject(forKey: kestrelLabelKey) }
        objectWillChange.send()
    }
}

extension Notification.Name {
    static let kestrelGuestIdentityChanged = Notification.Name("KestrelGuestIdentityChanged")
}

extension HomeScreenModel {
    /// Keep the slot in the dock, a folder or a page when a guest ID changes.
    func remapGuest(_ update: Notification) {
        guard let old = update.userInfo?["was"] as? String,
              let new = update.userInfo?["now"] as? String, old != new,
              sharedModel.apps.contains(where: { $0.homeKey == new }) else { return }
        func translate(_ items: [HomeItem]) -> [HomeItem] {
            items.map { $0 == .app(old) ? HomeItem.app(new) : $0 }
        }
        var copy = layout
        copy.pages = copy.pages.map(translate)
        copy.dock = translate(copy.dock)
        for (key, value) in copy.folders {
            var folder = value
            folder.items = translate(folder.items)
            copy.folders[key] = folder
        }
        layout = copy
        syncApps(sharedModel.apps)
        HomeLayoutStorage.save(layout)
    }
}

@available(iOS 26.0, *)
enum KIconImport {
    static func png(_ url: URL) throws -> Data {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 1024,
                                        kCGImageSourceCreateThumbnailWithTransform: true]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw KStoreDownload.Problem("Select a readable image file.")
        }
        let side = min(image.width, image.height)
        let box = CGRect(x: (image.width-side)/2, y: (image.height-side)/2, width: side, height: side)
        guard side > 0, let clip = image.cropping(to: box), let bytes = UIImage(cgImage: clip).pngData() else {
            throw KStoreDownload.Problem("The icon could not be cropped.")
        }
        return bytes
    }
}

@available(iOS 26.0, *)
struct KGuestAppearance: View {
    @ObservedObject var app: LCAppModel
    @State private var label = ""
    @State private var picking = false
    @State private var message: String?
    @AppStorage(KStudio.revisionKey) private var revision = 0
    private var name: String { label.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Section {
            HStack(spacing: 16) {
                HomeAppIconImage(app: app, isDark: false)
                    .frame(width: 64, height: 64)
                    .clipShape(.rect(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 6) {
                    TextField("App name", text: $label)
                        .autocorrectionDisabled()
                        .onChange(of: label) { _, text in if text.count > 42 { label = String(text.prefix(42)) } }
                    Text(app.appInfo.displayName() ?? "Original name").font(.footnote).foregroundStyle(.secondary)
                }
            }.padding(.vertical, 6)
            HStack {
                Button("Save Name") { app.labelInKestrel(name) }
                    .buttonStyle(.glassProminent)
                    .disabled(name == app.displayName || !KV2Rules.validName(name))
                Button("Reset Name") { app.labelInKestrel(nil); label = app.displayName }
                    .buttonStyle(.glass).disabled(app.kestrelLabel == nil)
            }
            HStack {
                Button("Choose Icon", systemImage: "photo") { picking = true }.buttonStyle(.glass)
                if KStudio.iconImage(for: app.bundleIdentifier, revision: revision) != nil {
                    Button("Reset Icon") { KStudio.removeIcon(for: app.bundleIdentifier) }.buttonStyle(.glass)
                }
            }
        } header: { Text("Home Screen appearance") } footer: {
            Text("The name applies to this copy. Icons apply to all guests sharing its bundle ID. The original IPA stays unchanged.")
        }
        .onAppear { label = app.displayName }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.image]) { result in
            guard case .success(let file) = result else { return }
            do {
                guard KStudio.setIcon(try KIconImport.png(file), for: app.bundleIdentifier) else {
                    throw KStoreDownload.Problem("The icon couldn't be saved.")
                }
            } catch { message = error.localizedDescription }
        }
        .alert("App appearance", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: { Text(message ?? "") }
    }
}
