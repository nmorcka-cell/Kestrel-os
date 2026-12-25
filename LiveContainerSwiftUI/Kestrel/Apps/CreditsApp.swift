//
//  CreditsApp.swift
//  Kestrel OS
//
//  Credits and legal notices. Kestrel OS runs real apps with LiveContainer,
//  which is free software under the GNU Affero General Public License v3.0.
//

import SwiftUI

@available(iOS 26.0, *)
enum KestrelCredits {
    static let liveContainerRepo = URL(string: "https://github.com/LiveContainer/LiveContainer")!
    static let liveContainerDocs = URL(string: "https://livecontainer.github.io/docs/intro")!
    static let license = URL(string: "https://github.com/LiveContainer/LiveContainer/blob/main/LICENSE")!
    static let liveContainerVersion = "3.8.16 (commit 8db9124, Dec 19 2026)"

    /// People and projects LiveContainer's own README and history credit.
    static let liveContainerPeople: [(String, String)] = [
        ("Duy Tran Khanh (@khanhduytran0)", "Creator and lead developer"),
        ("@hugeBlack", "SwiftUI interface and a large share of the code"),
        ("@Staubgeborener", "Automatic AltStore/SideStore source updater"),
        ("@fkunn1326", "Improved app hiding"),
        ("@Vishram1123", "Shortcuts and iOS 26+ JIT script support"),
        ("@slds1", "Dynamic color"),
        ("@StephenDev0", "AltStore source support"),
        ("@claration", "Original Security.framework signer"),
        ("@haxi0 and @m1337v", "LiveContainer icon"),
        ("SideStore", "P12 parsing code"),
    ]

    static let thirdParty: [(String, String)] = [
        ("litehook by opa334", "MIT License"),
        ("CFastFind by Linus Henze", "MIT License"),
        ("xpn: Restoring Dyld Memory Loading", "Technique used to load apps"),
        ("FrontBoardAppLauncher", "Basis of multitasking support"),
    ]
}

@available(iOS 26.0, *)
struct CreditsApp: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "square.stack.3d.up.fill")
                            .font(.system(size: 44, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 84, height: 84)
                            .background(
                                LinearGradient(colors: AppID.apps.colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        Text("Powered by LiveContainer").font(.title2.bold())
                        Text("The Apps area of Kestrel OS, which installs and runs real .ipa apps, is LiveContainer's open-source engine and app manager.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }

                Section("LiveContainer") {
                    linkRow("Source code on GitHub", "LiveContainer/LiveContainer", KestrelCredits.liveContainerRepo)
                    linkRow("Documentation", "livecontainer.github.io", KestrelCredits.liveContainerDocs)
                    HStack {
                        Text("Version used")
                        Spacer()
                        Text(KestrelCredits.liveContainerVersion)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                }

                Section("Created by") {
                    ForEach(KestrelCredits.liveContainerPeople, id: \.0) { person in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(person.0).font(.body.weight(.medium))
                            Text(person.1).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Text("…and everyone else who has contributed code and translations to LiveContainer.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("LiveContainer builds on") {
                    ForEach(KestrelCredits.thirdParty, id: \.0) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.0)
                            Text(item.1).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    linkRow("GNU Affero General Public License v3.0", "Read the full license", KestrelCredits.license)
                } header: {
                    Text("License")
                } footer: {
                    Text("LiveContainer is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General Public License as published by the Free Software Foundation, version 3. It is distributed WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. Kestrel OS is a modified version of LiveContainer (changed Dec 25 2026: the Kestrel OS desktop and apps were added on top), and its complete source code is available under the same license.")
                }

                Section("Kestrel OS") {
                    Text("The Kestrel OS desktop, Liquid Glass design and built-in apps are the Kestrel OS additions on top of LiveContainer.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Credits")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func linkRow(_ title: String, _ subtitle: String, _ url: URL) -> some View {
        Button {
            openURL(url)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary)
                    Text(subtitle).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "arrow.up.right.square").foregroundStyle(.tint)
            }
        }
    }
}

/// Shown only for an instant: opening "Apps" switches to LiveContainer's manager.
@available(iOS 26.0, *)
struct AppsLauncherApp: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text("Opening Apps…").foregroundStyle(.secondary)
            Button("Open Apps") {
                KestrelBridge.shared.openContainer()
            }
            .buttonStyle(.glassProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { KestrelBridge.shared.openContainer() }
    }
}
