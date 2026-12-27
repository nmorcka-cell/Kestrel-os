//  Modified for Kestrel OS on 2026-12-26 (zContainer's own settings and Zeus screens removed).
//
//  EngineOptions.swift
//  Kestrel OS
//

import SwiftUI

/// The app engine's options that Kestrel Settings doesn't have elsewhere. They
/// show under Settings > Advanced, and by themselves in safe mode, when
/// Kestrel's own desktop doesn't run.
struct EngineOptions: View {
    @EnvironmentObject private var sharedModel: SharedModel
    @AppStorage("LCSelected32BitEmulator", store: LCUtils.appGroupUserDefault) private var emulator = ""
    @AppStorage("LCSwitchAppWithoutAsking", store: LCUtils.appGroupUserDefault) private var switchesQuietly = true
    @AppStorage("LCOpenWebPageWithoutAsking", store: LCUtils.appGroupUserDefault) private var opensPagesQuietly = false
    @AppStorage("ZCTweakAutoSign", store: LCUtils.appGroupUserDefault) private var signsTweaks = true
    @AppStorage(HomeDockRecents.settingKey) private var showsDockRecents = true
    @State private var keepsAwake = KeepScreenAwake.masterEnabled
    @State private var locksRotation = ScreenOrientationLock.masterEnabled
    @State private var isShowingHidden = false

    var body: some View {
        Section {
            NavigationLink("App Windows") { LCMultitaskSettingView().settingsPageMargins() }
            Toggle("Switch Apps Without Asking", isOn: $switchesQuietly)
            Toggle("Open Web Pages Without Asking", isOn: $opensPagesQuietly)
            Picker("32-Bit Emulator", selection: $emulator) {
                Text("None").tag("")
                ForEach(sharedModel.arm32EmuApps, id: \.self) { app in
                    Text(app.displayName).tag(app.appInfo.relativeBundlePath ?? "")
                }
            }
        } header: {
            Text("Running Apps")
        }

        Section {
            Toggle("Keep the Screen On", isOn: $keepsAwake)
                .onChange(of: keepsAwake) { _, isOn in KeepScreenAwake.masterEnabled = isOn }
            if keepsAwake {
                NavigationLink("Choose Apps to Keep On") { KeepScreenAwakeSettingsView().settingsPageMargins() }
            }
            Toggle("Lock Rotation", isOn: $locksRotation)
                .onChange(of: locksRotation) { _, isOn in ScreenOrientationLock.masterEnabled = isOn }
            if locksRotation {
                NavigationLink("Choose Apps to Lock") { ScreenOrientationLockSettingsView().settingsPageMargins() }
            }
        } header: {
            Text("Screen")
        }

        Section {
            NavigationLink("Falling Effects") { AnimationSettingsView().settingsPageMargins() }
            if !SharedModel.isPhone { Toggle("Recent Apps in the Dock", isOn: $showsDockRecents) }
        } header: {
            Text("Home Screen")
        } footer: {
            Text("Falling Effects are things like meteors over the Home Screen.")
        }

        Section {
            Button("Hidden Apps") {
                Task {
                    if (try? await LCUtils.authenticateUser()) == true { isShowingHidden = true }
                }
            }
            NavigationLink("Tweak Folders") { LCTweakFolderView(baseUrl: LCPath.tweakPath, isRoot: true).settingsPageMargins() }
            Toggle("Sign Tweaks Automatically", isOn: $signsTweaks)
        } header: {
            Text("Apps and Tweaks")
        }
        .sheet(isPresented: $isShowingHidden) {
            NavigationStack {
                HiddenAppsSettingsView()
                    .settingsPageMargins()
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { isShowingHidden = false } } }
            }
        }

        Section {
            if #available(iOS 26.0, *) {
                NavigationLink("Troubleshooter") {
                    Form { KTroubleshooterPage() }.navigationTitle("Troubleshooter").navigationBarTitleDisplayMode(.inline)
                }
            }
            NavigationLink("Storage") { LCStorageManagementView().settingsPageMargins() }
            NavigationLink("Clean Up App Data") { LCDataManagementView().settingsPageMargins() }
            NavigationLink("Signing Test Details") { LCJITLessDiagnoseView().settingsPageMargins() }
            NavigationLink("Reset") { ResetSettingsView().settingsPageMargins() }
        } header: {
            Text("Storage and Repair")
        }
    }
}
