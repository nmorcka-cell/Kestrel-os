//  Modified for Kestrel OS on 2026-12-26 (English text).
//
//  TendiesSettingsSection.swift
//  LiveContainerSwiftUI
//
//  Tendies wallpaper support: the Settings > Wallpaper section
//  for tendies packages — an import row, then the imported
//  packages as a grid of poster thumbnails (no file names).
//  Tapping a thumbnail makes it the wallpaper; the section's Edit button
//  shows delete badges (and deletion falls back to the halo when it was
//  the current one).
//
//  Removal: delete the Tendies folder and revert the touch
//  points listed in the prototype report.
//

import SwiftUI
import UniformTypeIdentifiers

struct TendiesSettingsSection: View {
    @Environment(WallpaperStore.self) private var wallpaper
    @State private var isImporting = false
    @State private var isEditing = false
    @State private var packages: [TendiesPackage] = []
    @State private var posters: [String: UIImage] = [:]
    @State private var failure: String?
    @State private var isShowingFailure = false

    private let columns = [GridItem(.adaptive(minimum: 76, maximum: 96), spacing: 12)]

    var body: some View {
        Section {
            Button {
                isImporting = true
            } label: {
                Text("Import Tendies File")
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color(UIColor.tertiarySystemFill)))
            }
            .buttonStyle(.plain)
            .disabled(wallpaper.isPreparing)

            if !packages.isEmpty {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(packages, id: \.id) { package in
                        thumbnail(for: package)
                    }
                }
                .padding(.vertical, 4)
                .listRowSeparator(.hidden)
            }
        } header: {
            HStack {
                Text("Tendies Live Wallpapers")
                Spacer()
                if !packages.isEmpty {
                    Button(isEditing ? "Done" : "Edit") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isEditing.toggle()
                        }
                    }
                    .font(.system(.body).weight(.semibold))
                    .textCase(nil)
                }
            }
        } footer: {
            Text("Import a .tendies wallpaper pack to play its layered animation on the Home Screen. Tap a thumbnail to switch; delete them in Edit.")
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [UTType(filenameExtension: "tendies") ?? .zip, .zip]
        ) { result in
            switch result {
            case .success(let url):
                importPackage(at: url)
            case .failure(let error):
                failure = error.localizedDescription
                isShowingFailure = true
            }
        }
        .alert("zc.wallpaper.failedTitle".loc, isPresented: $isShowingFailure, presenting: failure) { _ in
            Button("lc.common.ok".loc) { }
        } message: { failure in
            Text(failure)
        }
        .onAppear {
            reload()
        }
    }

    private func thumbnail(for package: TendiesPackage) -> some View {
        let isCurrent = wallpaper.tendiesPackageID == package.id
        return ZStack(alignment: .topLeading) {
            Button {
                if !isEditing {
                    apply(package)
                }
            } label: {
                ZStack {
                    if let poster = posters[package.id] {
                        Image(uiImage: poster)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Color(UIColor.tertiarySystemFill)
                        Image(systemName: "photo")
                            .foregroundStyle(.secondary)
                    }
                }
                .aspectRatio(9 / 19.5, contentMode: .fill)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(isCurrent ? Color.accentColor : Color.primary.opacity(0.08),
                                      lineWidth: isCurrent ? 2.5 : 1)
                }
                .overlay(alignment: .bottomTrailing) {
                    if isCurrent {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.accentColor, Color(UIColor.systemBackground))
                            .padding(5)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(wallpaper.isPreparing)
            .accessibilityLabel(package.displayName)

            if isEditing {
                // iOS edit-mode delete badge: a gray circle with
                // a white ✕, overlapping the thumbnail's corner.
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        delete(package)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color(UIColor.systemGray)))
                        .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
                }
                .buttonStyle(.plain)
                .offset(x: -7, y: -7)
                .accessibilityLabel("Delete \(package.displayName)")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .task(id: package.id) {
            loadPoster(for: package)
        }
    }

    private func reload() {
        packages = TendiesStore.imported()
        for package in packages {
            if let cached = TendiesStore.cachedPoster(for: package) {
                posters[package.id] = cached
            }
        }
    }

    private func loadPoster(for package: TendiesPackage) {
        guard posters[package.id] == nil else { return }
        if let cached = TendiesStore.cachedPoster(for: package) {
            posters[package.id] = cached
            return
        }
        // Poster rendering builds layer trees; it runs on the
        // main actor, once per package, then caches to disk.
        // The grid keeps a downsampled copy.
        if let poster = TendiesRenderer.posterImage(for: package) {
            TendiesStore.storePoster(poster, for: package)
            posters[package.id] = TendiesStore.cachedPoster(for: package) ?? poster
        }
    }

    private func importPackage(at url: URL) {
        Task {
            do {
                let scoped = url.startAccessingSecurityScopedResource()
                defer {
                    if scoped {
                        url.stopAccessingSecurityScopedResource()
                    }
                }
                let package = try await Task.detached(priority: .userInitiated) {
                    try TendiesStore.import(from: url)
                }.value
                reload()
                apply(package)
            } catch {
                failure = error.localizedDescription
                isShowingFailure = true
            }
        }
    }

    private func apply(_ package: TendiesPackage) {
        Task {
            do {
                try await wallpaper.setTendies(package)
            } catch {
                failure = error.localizedDescription
                isShowingFailure = true
            }
        }
    }

    private func delete(_ package: TendiesPackage) {
        if wallpaper.tendiesPackageID == package.id {
            wallpaper.useDefault()
        }
        TendiesStore.delete(id: package.id)
        posters[package.id] = nil
        reload()
        if packages.isEmpty {
            isEditing = false
        }
    }
}
