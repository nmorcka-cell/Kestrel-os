//
//  PerchApp.swift
//  Kestrel OS — Perch tweak store
//
//  A tweak store in the spirit of Sileo, made for Kestrel OS: add APT repos,
//  browse and search packages, and put app tweaks into the apps you run in
//  Kestrel. Tweaks for SpringBoard and the rest of the system need a
//  jailbroken device, so Perch says so instead of pretending.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

@available(iOS 26.0, *)
enum PerchStyle {
    static let colors = [Color(red: 1.00, green: 0.62, blue: 0.25), Color(red: 0.55, green: 0.25, blue: 0.95)]
    static let accent = Color(red: 0.62, green: 0.35, blue: 1.00)
    static var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

@available(iOS 26.0, *)
struct PerchApp: View {
    @ObservedObject private var store = PerchStore.shared

    var body: some View {
        TabView(selection: $store.tab) {
            Tab("Browse", systemImage: "puzzlepiece.extension", value: PerchTab.browse) {
                PerchBrowseView()
            }
            Tab("Sources", systemImage: "tray.2", value: PerchTab.sources) {
                PerchSourcesView()
            }
            Tab("Installed", systemImage: "checkmark.seal", value: PerchTab.installed) {
                PerchInstalledView()
            }
            .badge(store.updateCount)
            Tab("Terminal", systemImage: "apple.terminal", value: PerchTab.terminal) {
                PerchTerminalView()
            }
            Tab("From Files", systemImage: "folder.badge.plus", value: PerchTab.local) {
                PerchLocalView()
            }
        }
        .environmentObject(store)
        .tint(PerchStyle.accent)
        .onAppear { store.loadIfNeeded() }
    }
}

// MARK: - Shared pieces

/// A package or repo icon, with a Perch-style tile when there's none.
@available(iOS 26.0, *)
struct PerchIcon: View {
    let url: URL?
    var size: CGFloat = 52
    var symbol = "puzzlepiece.extension.fill"

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: size * 0.24, style: .continuous) }

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.stroke(.white.opacity(0.15), lineWidth: 1))
    }

    private var placeholder: some View {
        shape.fill(PerchStyle.gradient)
            .overlay(Image(systemName: symbol).font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(.white))
    }
}

/// The plain-words note about what Perch can and can't do.
@available(iOS 26.0, *)
struct PerchNoticeCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "info.circle.fill")
                .font(.title3)
                .foregroundStyle(PerchStyle.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text("Apps and app tweaks")
                    .font(.subheadline.weight(.semibold))
                Text("Perch adds jailbreak apps to Kestrel and puts tweaks into apps you run here. Tweaks for SpringBoard, the Lock Screen, Control Center or the system need a jailbroken device, so they won't work here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kestrelGlass(RoundedRectangle(cornerRadius: 20, style: .continuous), tint: PerchStyle.accent.opacity(0.12))
    }
}

@available(iOS 26.0, *)
struct PerchBadge: View {
    let text: String
    var color: Color = .secondary

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.15), in: Capsule())
    }
}

@available(iOS 26.0, *)
struct PerchPackageRow: View {
    let package: PerchPackage
    @EnvironmentObject private var store: PerchStore

    var body: some View {
        HStack(spacing: 12) {
            PerchIcon(url: package.iconURL, size: 50)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(package.name)
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                    if package.isPaid {
                        PerchBadge(text: "Paid", color: .orange)
                    }
                    if !store.installs(for: package.identifier).isEmpty {
                        PerchBadge(text: "Installed", color: .green)
                    }
                }
                if !package.summary.isEmpty {
                    Text(package.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Text("\(package.version) · \(store.repoName(for: package.repoURL))")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Browse

@available(iOS 26.0, *)
struct PerchBrowseView: View {
    @EnvironmentObject private var store: PerchStore
    @State private var query = ""
    @State private var section: String?

    private let limit = 300

    var body: some View {
        let results = store.search(query, section: section)
        NavigationStack {
            List {
                if store.repos.isEmpty {
                    Section {
                        VStack(spacing: 14) {
                            PerchIcon(url: nil, size: 72)
                            Text("Add a source to get started")
                                .font(.headline)
                            Text("Sources are the repos you know from Cydia and Sileo. Add one, and its tweaks show up here.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button("Add a source") { store.tab = .sources }
                                .buttonStyle(.glassProminent)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                    }
                    Section { PerchNoticeCard() }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                } else {
                    if query.isEmpty && !store.sections.isEmpty {
                        Section {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    sectionChip(nil, title: "All")
                                    ForEach(store.sections, id: \.self) { name in
                                        sectionChip(name, title: name)
                                    }
                                }
                                .padding(.vertical, 4)
                                .padding(.horizontal, 2)
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12))
                    }
                    Section {
                        if results.isEmpty {
                            Text(store.sortedPackages.isEmpty
                                 ? (store.refreshing.isEmpty ? "No packages loaded yet. Pull down to refresh your sources." : "Loading packages…")
                                 : "No tweaks match that.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(results.prefix(limit)) { package in
                            NavigationLink(value: package) {
                                PerchPackageRow(package: package)
                            }
                        }
                    } header: {
                        Text(section ?? (query.isEmpty ? "All packages" : "Results"))
                    } footer: {
                        if results.count > limit {
                            Text("Showing \(limit) of \(results.count). Search to narrow it down.")
                        }
                    }
                }
            }
            .navigationTitle("Perch")
            .kPage()
            .navigationDestination(for: PerchPackage.self) { package in
                PerchPackageDetail(package: package)
            }
            .searchable(text: $query, prompt: "Search tweaks")
            .refreshable { await store.refreshAll() }
        }
    }

    private func sectionChip(_ value: String?, title: String) -> some View {
        Button {
            withAnimation(.snappy) { section = value }
        } label: {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .foregroundStyle(section == value ? .white : .primary)
        }
        .buttonStyle(.plain)
        .kestrelGlass(Capsule(), tint: section == value ? PerchStyle.accent : nil, interactive: true)
    }
}

// MARK: - Package page

@available(iOS 26.0, *)
struct PerchPackageDetail: View {
    let package: PerchPackage
    @EnvironmentObject private var store: PerchStore
    @Environment(\.openURL) private var openURL
    @State private var staged: PerchStaged?
    @State private var problem: String?

    private var installed: [PerchInstall] { store.installs(for: package.identifier) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 16) {
                    PerchIcon(url: package.iconURL, size: 88)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(package.name)
                            .font(.title2.weight(.bold))
                            .lineLimit(2)
                        if let author = package.author ?? package.maintainer {
                            Text(author)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        getButton
                    }
                }

                if package.isPaid {
                    warning("This is a paid tweak. Perch can't buy tweaks, so it can't install this one.")
                } else if package.looksSystemWide {
                    warning("This looks like a tweak for the home screen or the system. Perch checks after downloading, and only app tweaks can be installed.")
                }

                if !package.summary.isEmpty || !package.details.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        if !package.summary.isEmpty {
                            Text(package.summary).font(.headline)
                        }
                        if !package.details.isEmpty {
                            Text(package.details).font(.body).foregroundStyle(.secondary)
                        }
                    }
                }

                if !installed.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Installed in").font(.headline)
                        ForEach(installed) { install in
                            HStack {
                                Image(systemName: install.target == .allApps ? "square.grid.3x3.fill" : "app.fill")
                                    .foregroundStyle(PerchStyle.accent)
                                VStack(alignment: .leading) {
                                    Text(install.target.label)
                                    Text("Version \(install.version)").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Remove", role: .destructive) { store.uninstall(install) }
                                    .buttonStyle(.glass)
                            }
                        }
                    }
                    .padding(14)
                    .kestrelGlass(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }

                VStack(spacing: 0) {
                    infoRow("Version", package.version)
                    infoRow("Package", package.identifier)
                    if let section = package.section { infoRow("Section", section) }
                    if let size = package.sizeText { infoRow("Download", size) }
                    if let arch = package.architecture {
                        infoRow("Built for", arch.hasPrefix("iphoneos-arm64") ? "Rootless jailbreaks" : (arch == "iphoneos-arm" ? "Rootful jailbreaks" : arch))
                    }
                    infoRow("Source", store.repoName(for: package.repoURL))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .kestrelGlass(RoundedRectangle(cornerRadius: 20, style: .continuous))

                if let depiction = package.depictionURL {
                    Button {
                        openURL(depiction)
                    } label: {
                        Label("More on the developer's page", systemImage: "safari")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                }

                PerchNoticeCard()
            }
            .padding(20)
        }
        .navigationTitle(package.name)
        .kPage()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $staged) { staged in
            PerchInstallSheet(staged: staged)
                .environmentObject(store)
        }
        .reportsTrouble(.tweak, code: "TWEAK-GET", problem, doing: "Getting the tweak \(package.name) in Perch")
        .alert("Couldn't get this tweak", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    @ViewBuilder
    private var getButton: some View {
        Button {
            Task {
                do {
                    staged = try await store.prepare(package)
                } catch {
                    problem = error.localizedDescription
                }
            }
        } label: {
            if store.working == package.id {
                ProgressView().padding(.horizontal, 12)
            } else {
                Text(package.isPaid ? "Paid" : (installed.isEmpty ? "Get" : "Add to apps"))
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 8)
            }
        }
        .buttonStyle(.glassProminent)
        .disabled(package.isPaid || store.working != nil)
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(value).multilineTextAlignment(.trailing).textSelection(.enabled)
        }
        .font(.subheadline)
        .padding(.vertical, 9)
    }

    private func warning(_ text: String) -> some View {
        Label {
            Text(text).font(.footnote).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kestrelGlass(RoundedRectangle(cornerRadius: 18, style: .continuous), tint: .orange.opacity(0.12))
    }
}

// MARK: - Picking apps

@available(iOS 26.0, *)
struct PerchInstallSheet: View {
    let staged: PerchStaged
    @EnvironmentObject private var store: PerchStore
    @Environment(\.dismiss) private var dismiss
    @State private var allApps = false
    @State private var chosen: Set<String> = []
    @State private var installing = false
    @State private var doneNotes: [String]?
    @State private var problem: String?
    @State private var addingApp: String?

    private var apps: [LCAppModel] { store.guestApps }

    private var contentsLine: String {
        var parts: [String] = []
        if !staged.tweaks.isEmpty {
            parts.append(staged.tweaks.count == 1 ? "1 tweak library" : "\(staged.tweaks.count) tweak libraries")
        }
        if !staged.apps.isEmpty {
            parts.append(staged.apps.count == 1 ? "1 app" : "\(staged.apps.count) apps")
        }
        return parts.joined(separator: " and ")
    }

    private func bundleID(_ app: LCAppModel) -> String { app.appInfo.bundleIdentifier() ?? "" }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        PerchIcon(url: staged.package.iconURL, size: 56)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(staged.package.name).font(.headline)
                            Text("Version \(staged.package.version) · \(contentsLine)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if !staged.apps.isEmpty {
                    Section {
                        ForEach(staged.apps) { app in
                            HStack(spacing: 12) {
                                Image(systemName: "app.badge.fill")
                                    .font(.title2)
                                    .foregroundStyle(PerchStyle.accent)
                                    .frame(width: 34, height: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(app.name)
                                    Text(app.bundleID).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                if addingApp == app.id {
                                    ProgressView()
                                } else {
                                    Button("Add") { addApp(app) }
                                        .buttonStyle(.glassProminent)
                                        .disabled(addingApp != nil)
                                }
                            }
                        }
                    } header: {
                        Text("Apps in this package")
                    } footer: {
                        Text("Adds the app to Kestrel's Apps screen, the same way an imported .ipa is added. You can remove it there.")
                    }
                }

                if staged.tweaks.isEmpty {
                    EmptyView()
                } else if staged.systemOnly {
                    Section {
                        Label("This tweak only changes SpringBoard, system services or Apple's own apps. Those need a jailbroken device, so Perch can't install it.", systemImage: "xmark.octagon.fill")
                            .foregroundStyle(.red)
                    }
                } else if staged.usableTweaks.isEmpty {
                    Section {
                        Label("None of the libraries in this package can load in Kestrel's apps.", systemImage: "xmark.octagon.fill")
                            .foregroundStyle(.red)
                    }
                }

                let tweakNotes = staged.notes + staged.tweaks.flatMap(\.notes)
                if !tweakNotes.isEmpty {
                    Section("Before you install") {
                        ForEach(tweakNotes, id: \.self) { note in
                            Label(note, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(.primary, .orange)
                        }
                    }
                }

                if staged.canInstall {
                    Section {
                        Toggle("All apps", isOn: $allApps)
                    } footer: {
                        Text("Loads into every app you run in Kestrel. Pick single apps below instead to keep it to them.")
                    }

                    Section {
                        if apps.isEmpty {
                            Text("No apps yet. Add apps with the Apps icon on the home screen first.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(apps, id: \.self) { app in
                            appRow(app)
                        }
                    } header: {
                        Text("Apps")
                    } footer: {
                        Text("Close and reopen an app for its tweaks to load. Each app keeps Perch's tweaks in its own tweak folder.")
                    }
                }
            }
            .navigationTitle("Install")
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if staged.tweaks.isEmpty {
                        EmptyView()
                    } else if installing {
                        ProgressView()
                    } else {
                        Button("Install") { runInstall() }
                            .disabled(!staged.canInstall || (!allApps && chosen.isEmpty))
                    }
                }
            }
            .onAppear {
                let wanted = staged.filterBundleIDs
                chosen = Set(apps.map(bundleID).filter { wanted.contains($0.lowercased()) })
            }
            .onDisappear { store.discard(staged) }
            .alert("Installed", isPresented: Binding(get: { doneNotes != nil }, set: { if !$0 { doneNotes = nil; dismiss() } })) {
                Button("OK") { doneNotes = nil; dismiss() }
            } message: {
                Text((["Close and reopen the app to load \(staged.package.name)."] + (doneNotes ?? [])).joined(separator: "\n\n"))
            }
            .reportsTrouble(.tweak, code: "TWEAK-INSTALL", problem, doing: "Installing the tweak \(staged.package.name) in Perch")
            .alert("Couldn't install", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        }
    }

    @ViewBuilder
    private func appRow(_ app: LCAppModel) -> some View {
        let id = bundleID(app)
        let shared = app.appInfo.isShared
        Button {
            guard !shared else { return }
            if chosen.contains(id) { chosen.remove(id) } else { chosen.insert(id) }
        } label: {
            HStack(spacing: 12) {
                if let icon = app.appInfo.cachedHomeScreenIconIsDarkIcon(false) {
                    Image(uiImage: icon)
                        .resizable()
                        .frame(width: 34, height: 34)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else {
                    Image(systemName: "app.fill")
                        .font(.title2)
                        .frame(width: 34, height: 34)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.appInfo.displayName() ?? id).foregroundStyle(.primary)
                    Text(shared ? "Shared app: make it private in its settings to add tweaks" : id)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
                if !shared {
                    Image(systemName: chosen.contains(id) ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(chosen.contains(id) ? PerchStyle.accent : .secondary)
                }
            }
        }
        .disabled(shared)
    }

    private func addApp(_ app: PerchStagedApp) {
        addingApp = app.id
        Task {
            do {
                try await store.addApp(app)
                addingApp = nil
                dismiss()
            } catch {
                problem = error.localizedDescription
                addingApp = nil
            }
        }
    }

    private func runInstall() {
        installing = true
        let selected = apps.filter { chosen.contains(bundleID($0)) }
        Task {
            do {
                doneNotes = try await store.install(staged, allApps: allApps, apps: selected)
            } catch {
                problem = error.localizedDescription
            }
            installing = false
        }
    }
}

// MARK: - Sources

@available(iOS 26.0, *)
struct PerchSourcesView: View {
    @EnvironmentObject private var store: PerchStore
    @State private var adding = false
    @State private var newURL = ""
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PerchNoticeCard()
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    if store.repos.isEmpty {
                        Text("No sources yet. Tap + and type the address of a Cydia or Sileo repo.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.repos) { repo in
                        repoRow(repo)
                            .swipeActions {
                                Button("Remove", role: .destructive) { store.removeRepo(repo.url) }
                                Button("Refresh") { Task { await store.refresh(repo.url) } }
                                    .tint(PerchStyle.accent)
                            }
                    }
                } header: {
                    Text("Your sources")
                }

                let suggestions = PerchStore.suggested.filter { item in
                    !store.repos.contains { $0.url.lowercased() == item.url.lowercased() }
                }
                if !suggestions.isEmpty {
                    Section {
                        ForEach(suggestions, id: \.url) { item in
                            HStack(spacing: 12) {
                                PerchIcon(url: URL(string: item.url + "CydiaIcon.png"), size: 40, symbol: "tray.2.fill")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name).font(.body.weight(.semibold))
                                    Text(item.about).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Add") { add(item.url) }
                                    .buttonStyle(.glass)
                            }
                        }
                    } header: {
                        Text("Popular sources")
                    } footer: {
                        Text("Well-known tweak stores. Perch installs only their free tweaks.")
                    }
                }
            }
            .navigationTitle("Sources")
            .kPage()
            .refreshable { await store.refreshAll() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        newURL = ""
                        adding = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add a source")
                }
            }
            .alert("Add a source", isPresented: $adding) {
                TextField("https://repo.example.com", text: $newURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                Button("Add") { add(newURL) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Type the repo's address, the same one you'd add in Sileo or Cydia.")
            }
            .reportsTrouble(.tweak, code: "TWEAK-SOURCE", problem, doing: "Adding a source in Perch")
            .alert("Source", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        }
    }

    private func add(_ url: String) {
        Task {
            if let message = await store.addRepo(url) {
                problem = message
            }
        }
    }

    private func repoRow(_ repo: PerchRepo) -> some View {
        HStack(spacing: 12) {
            PerchIcon(url: repo.iconURL, size: 44, symbol: "tray.2.fill")
            VStack(alignment: .leading, spacing: 2) {
                Text(repo.displayName).font(.body.weight(.semibold))
                Text(repo.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                if let error = repo.lastError {
                    Text(error).font(.caption).foregroundStyle(.red).lineLimit(3)
                } else if let date = repo.lastRefreshed {
                    Text("\(repo.packageCount) packages · updated \(date.formatted(.relative(presentation: .named)))")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
            if store.refreshing.contains(repo.url) {
                ProgressView()
            }
        }
    }
}

// MARK: - Installed

@available(iOS 26.0, *)
struct PerchInstalledView: View {
    @EnvironmentObject private var store: PerchStore
    @State private var busy: String?
    @State private var message: String?

    var body: some View {
        let grouped = Dictionary(grouping: store.installs, by: \.packageID)
        let ids = grouped.keys.sorted {
            (grouped[$0]?.first?.name ?? $0).localizedCaseInsensitiveCompare(grouped[$1]?.first?.name ?? $1) == .orderedAscending
        }
        NavigationStack {
            List {
                if ids.isEmpty {
                    ContentUnavailableView("No tweaks yet",
                                           systemImage: "puzzlepiece.extension",
                                           description: Text("Tweaks you install from Perch show up here."))
                }
                ForEach(ids, id: \.self) { id in
                    let records = grouped[id] ?? []
                    Section {
                        ForEach(records) { install in
                            HStack {
                                Image(systemName: install.target == .allApps ? "square.grid.3x3.fill" : "app.fill")
                                    .foregroundStyle(PerchStyle.accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(install.target.label)
                                    Text("Version \(install.version)").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .swipeActions {
                                Button("Remove", role: .destructive) { store.uninstall(install) }
                            }
                        }
                        if let first = records.first, let update = store.update(for: first) {
                            Button {
                                runUpdate(id)
                            } label: {
                                HStack {
                                    Label("Update to \(update.version)", systemImage: "arrow.down.circle.fill")
                                    Spacer()
                                    if busy == id { ProgressView() }
                                }
                            }
                            .disabled(busy != nil)
                        }
                    } header: {
                        HStack(spacing: 8) {
                            PerchIcon(url: records.first?.iconURL.flatMap { URL(string: $0) }, size: 22)
                            Text(records.first?.name ?? id)
                        }
                    } footer: {
                        Text("Swipe left on an app to take the tweak out of it.")
                    }
                }
            }
            .navigationTitle("Installed")
            .kPage()
            .refreshable { await store.refreshAll() }
            .alert("Perch", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private func runUpdate(_ id: String) {
        busy = id
        Task {
            do {
                let notes = try await store.updateEverywhere(id)
                message = (["Updated. Close and reopen your apps to load the new version."] + notes).joined(separator: "\n\n")
            } catch {
                message = error.localizedDescription
                KTrouble.report(.tweak, code: "TWEAK-UPDATE", message: error.localizedDescription, doing: "Updating the tweak \(id) in Perch")
            }
            busy = nil
        }
    }
}

/// Install a .deb or .dylib from Files into apps.
@available(iOS 26.0, *)
struct PerchLocalView: View {
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PerchLocalInstallButton()
                } footer: {
                    Text("Pick a .deb (a tweak or a jailbreak app) or a .dylib (a tweak library) saved in Files. Perch checks it can load, then asks which apps get it. Tweaks that only change SpringBoard or the system need a real jailbreak and can't be added.")
                }
                Section("Where they go") {
                    Text("Each app's tweaks go in its own folder inside Tweaks. Remove them in Perch's Installed tab.")
                        .font(.callout)
                }
            }
            .navigationTitle("From Files")
            .kPage()
        }
    }
}

/// A button that picks a .deb or .dylib and shows the install sheet.
@available(iOS 26.0, *)
struct PerchLocalInstallButton: View {
    @ObservedObject private var store = PerchStore.shared
    @State private var picking = false
    @State private var staged: PerchStaged?
    @State private var problem: String?

    var body: some View {
        Button {
            picking = true
        } label: {
            if store.working == "local" {
                HStack { Text("Checking the file…"); Spacer(); ProgressView() }
            } else {
                Label("Install a .deb or .dylib", systemImage: "shippingbox.and.arrow.backward")
            }
        }
        .disabled(store.working != nil)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.data, .item]) { result in
            guard case .success(let url) = result else { return }
            Task {
                do {
                    staged = try await store.prepareLocal(url)
                } catch {
                    problem = error.localizedDescription
                }
            }
        }
        .sheet(item: $staged) { staged in
            PerchInstallSheet(staged: staged)
                .environmentObject(store)
        }
        .reportsTrouble(.tweak, code: "TWEAK-FILE", problem, doing: "Adding a tweak from Files")
        .alert("Couldn't use that file", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }
}
