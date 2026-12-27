//  Modified for Kestrel OS on 2026-12-26 (zContainer's own settings and Zeus screens removed).
//
//  Keep Screen On and Screen Lock, each with one switch per app. From
//  zContainer's GeneralSettingsView.swift.
//

import SwiftUI

/// Settings > General > 屏幕常亮 (2.0.0.62): the master
/// switch and, under it, one switch per app. The master
/// and SideStore flags are plain statics backed by
/// defaults, so the page mirrors them in @State — the
/// inline version on the General page bound the toggles
/// straight to the statics, the body never re-ran, and
/// the app list never appeared. With the master off the
/// list is not shown.
struct KeepScreenAwakeSettingsView: View {
    @EnvironmentObject private var sharedModel: SharedModel
    @Environment(\.dismiss) private var dismiss

    @State private var masterOn = KeepScreenAwake.masterEnabled
    @State private var sideStoreOn = KeepScreenAwake.sideStoreEnabled
    @State private var showHiddenApps = false

    var body: some View {
        List {
            Section {
                Toggle(isOn: $masterOn) {
                    Text("zc.keepAwake.title".loc)
                }
            } footer: {
                Text(masterOn
                    ? "zc.keepAwake.footer".loc
                    : "zc.keepAwake.footer".loc + "\n" + "zc.keepAwake.footerOff".loc)
            }

            if masterOn {
                Section {
                    if ZCSideStoreSupport.isAvailable {
                        Toggle(isOn: $sideStoreOn) {
                            HStack(spacing: 12) {
                                if let icon = BuiltInSideStoreAppInfo.shared.homeScreenIconIsDarkIcon(false) {
                                    Image(uiImage: icon)
                                        .resizable()
                                        .frame(width: 29, height: 29)
                                        .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                                }
                                Text("Kestrel Sign's signer")
                            }
                        }
                    }
                    ForEach(keepAwakeApps, id: \.appInfo.relativeBundlePath) { app in
                        Toggle(isOn: Binding(
                            get: { app.uiKeepScreenAwake },
                            set: { app.uiKeepScreenAwake = $0 }
                        )) {
                            HStack(spacing: 12) {
                                Image(uiImage: app.appInfo.homeScreenIconIsDarkIcon(false))
                                    .resizable()
                                    .frame(width: 29, height: 29)
                                    .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                                Text(app.appInfo.displayName())
                            }
                        }
                    }
                } footer: {
                    Text("zc.keepAwake.listFooter".loc)
                }
                // Hidden apps never list directly
                // (2.0.0.115, Jonny, as Settings >
                // Apps): the entry at the bottom
                // asks Face ID, then a page of its
                // own shows them.
                if !keepAwakeHiddenApps.isEmpty {
                    Section {
                        Button {
                            Task {
                                showHiddenApps = (try? await LCUtils.authenticateUser()) ?? false
                            }
                        } label: {
                            SettingsDisclosureLabel(title: "lc.appList.hiddenApps".loc)
                        }
                    }
                }
            }
        }
        .navigationDestination(isPresented: $showHiddenApps) {
            List {
                ForEach(keepAwakeHiddenApps, id: \.appInfo.relativeBundlePath) { app in
                    Toggle(isOn: Binding(
                        get: { app.uiKeepScreenAwake },
                        set: { app.uiKeepScreenAwake = $0 }
                    )) {
                        HStack(spacing: 12) {
                            Image(uiImage: app.appInfo.homeScreenIconIsDarkIcon(false))
                                .resizable()
                                .frame(width: 29, height: 29)
                                .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                            Text(app.appInfo.displayName())
                        }
                    }
                }
            }
            .navigationTitle("lc.appList.hiddenApps".loc)
            .navigationBarTitleDisplayMode(.inline)
        }
        .navigationTitle("zc.keepAwake.title".loc)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: masterOn) { _, newValue in
            KeepScreenAwake.masterEnabled = newValue
            // Off is off: the page's job is picking
            // apps while the master is on, so turning
            // it off here returns to General.
            if !newValue {
                dismiss()
            }
        }
        .onChange(of: sideStoreOn) { _, newValue in
            KeepScreenAwake.sideStoreEnabled = newValue
        }
    }

    /// The apps 屏幕常亮 can pick (2.0.0.58): every
    /// installed app but shortcuts, which open
    /// outside zContainer.
    private var keepAwakeApps: [LCAppModel] {
        sharedModel.apps
            .filter { app in
                !app.uiIsShortcutApp
            }
            .sorted { $0.appInfo.displayName().localizedStandardCompare($1.appInfo.displayName()) == .orderedAscending }
    }

    private var keepAwakeHiddenApps: [LCAppModel] {
        sharedModel.hiddenApps
            .filter { !$0.uiIsShortcutApp }
            .sorted { $0.appInfo.displayName().localizedStandardCompare($1.appInfo.displayName()) == .orderedAscending }
    }
}

/// Settings > General > 屏幕方向锁定 (2.0.0.114): the
/// master switch and, under it, one switch per app,
/// mirroring the 屏幕常亮 page. The master and
/// SideStore flags and the picked bundle identifiers
/// are plain statics backed by defaults, so the page
/// mirrors them in @State. With the master off the
/// list is not shown and everything follows the
/// system. Settings is not listed: opened, it
/// follows the system like an unpicked app. The
/// box guest is listed like any guest.
struct ScreenOrientationLockSettingsView: View {
    @EnvironmentObject private var sharedModel: SharedModel
    @Environment(\.dismiss) private var dismiss

    @State private var masterOn = ScreenOrientationLock.masterEnabled
    @State private var sideStoreOn = ScreenOrientationLock.sideStoreEnabled
    @State private var lockedBundleIDs = ScreenOrientationLock.lockedBundleIDs
    @State private var showHiddenApps = false

    var body: some View {
        List {
            Section {
                Toggle(isOn: $masterOn) {
                    Text("zc.screenLock.title".loc)
                }
            } footer: {
                Text(masterOn
                    ? "zc.screenLock.footer".loc
                    : "zc.screenLock.footer".loc + "\n" + "zc.screenLock.footerOff".loc)
            }

            if masterOn {
                Section {
                    if ZCSideStoreSupport.isAvailable {
                        Toggle(isOn: $sideStoreOn) {
                            HStack(spacing: 12) {
                                if let icon = BuiltInSideStoreAppInfo.shared.homeScreenIconIsDarkIcon(false) {
                                    Image(uiImage: icon)
                                        .resizable()
                                        .frame(width: 29, height: 29)
                                        .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                                }
                                Text("Kestrel Sign's signer")
                            }
                        }
                    }
                    ForEach(screenLockApps, id: \.appInfo.relativeBundlePath) { app in
                        Toggle(isOn: Binding(
                            get: { lockedBundleIDs.contains(app.appInfo.bundleIdentifier() ?? "") },
                            set: { newValue in
                                guard let bundleID = app.appInfo.bundleIdentifier() else { return }
                                if newValue {
                                    lockedBundleIDs.insert(bundleID)
                                } else {
                                    lockedBundleIDs.remove(bundleID)
                                }
                                ScreenOrientationLock.lockedBundleIDs = lockedBundleIDs
                            }
                        )) {
                            HStack(spacing: 12) {
                                Image(uiImage: app.appInfo.homeScreenIconIsDarkIcon(false))
                                    .resizable()
                                    .frame(width: 29, height: 29)
                                    .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                                Text(app.appInfo.displayName())
                            }
                        }
                    }
                } footer: {
                    Text("zc.screenLock.listFooter".loc)
                }
                if !screenLockHiddenApps.isEmpty {
                    Section {
                        Button {
                            Task {
                                showHiddenApps = (try? await LCUtils.authenticateUser()) ?? false
                            }
                        } label: {
                            SettingsDisclosureLabel(title: "lc.appList.hiddenApps".loc)
                        }
                    }
                }
            }
        }
        .navigationDestination(isPresented: $showHiddenApps) {
            List {
                ForEach(screenLockHiddenApps, id: \.appInfo.relativeBundlePath) { app in
                    Toggle(isOn: Binding(
                        get: { lockedBundleIDs.contains(app.appInfo.bundleIdentifier() ?? "") },
                        set: { newValue in
                            guard let bundleID = app.appInfo.bundleIdentifier() else { return }
                            if newValue {
                                lockedBundleIDs.insert(bundleID)
                            } else {
                                lockedBundleIDs.remove(bundleID)
                            }
                            ScreenOrientationLock.lockedBundleIDs = lockedBundleIDs
                        }
                    )) {
                        HStack(spacing: 12) {
                            Image(uiImage: app.appInfo.homeScreenIconIsDarkIcon(false))
                                .resizable()
                                .frame(width: 29, height: 29)
                                .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                            Text(app.appInfo.displayName())
                        }
                    }
                }
            }
            .navigationTitle("lc.appList.hiddenApps".loc)
            .navigationBarTitleDisplayMode(.inline)
        }
        .navigationTitle("zc.screenLock.title".loc)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: masterOn) { _, newValue in
            ScreenOrientationLock.masterEnabled = newValue
            // Off is off, as on the 屏幕常亮 page.
            if !newValue {
                dismiss()
            }
        }
        .onChange(of: sideStoreOn) { _, newValue in
            ScreenOrientationLock.sideStoreEnabled = newValue
        }
    }

    /// The apps 屏幕锁定 can pick (2.0.0.114): every
    /// installed app but shortcuts, which open
    /// outside zContainer, and apps with no bundle
    /// identifier to persist the pick by. Two copies
    /// of one bundle identifier share a pick.
    private var screenLockApps: [LCAppModel] {
        sharedModel.apps
            .filter { app in
                !app.uiIsShortcutApp
                    && !(app.appInfo.bundleIdentifier() ?? "").isEmpty
            }
            .sorted { $0.appInfo.displayName().localizedStandardCompare($1.appInfo.displayName()) == .orderedAscending }
    }

    private var screenLockHiddenApps: [LCAppModel] {
        sharedModel.hiddenApps
            .filter { app in
                !app.uiIsShortcutApp
                    && !(app.appInfo.bundleIdentifier() ?? "").isEmpty
            }
            .sorted { $0.appInfo.displayName().localizedStandardCompare($1.appInfo.displayName()) == .orderedAscending }
    }
}
