//
//  CreditsApp.swift
//  Kestrel OS
//
//  Credits and legal notices. Kestrel OS runs real apps with zContainer,
//  which is built on LiveContainer. Both are free software under the
//  GNU Affero General Public License v3.0.
//

import SwiftUI

@available(iOS 26.0, *)
enum KestrelCredits {
    static let zContainerRepo = URL(string: "https://github.com/Jonny-Zhou/zContainer")!
    static let zeusRepo = URL(string: "https://github.com/getzeusapp/LiveContainer")!
    static let zContainerVersion = "2.0.0.123 (commit 7562068, Dec 25 2026)"
    static let liveContainerRepo = URL(string: "https://github.com/LiveContainer/LiveContainer")!
    static let liveContainerDocs = URL(string: "https://livecontainer.github.io/docs/intro")!
    static let sideStoreRepo = URL(string: "https://github.com/SideStore/SideStore")!
    static let sideStoreBuildRepo = URL(string: "https://github.com/LiveContainer/SideStore")!
    static let license = URL(string: "https://github.com/LiveContainer/LiveContainer/blob/main/LICENSE")!
    static let liveContainerVersion = "Included in zContainer 2.0.0.123"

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
        ("SideStore by the SideStore team, the signer in Kestrel Sign (LiveContainer's build of 0.7.0, commit 6c257acf, unchanged)", "GNU AGPL v3.0"),
        ("AltStore by Riley Testut, which SideStore is based on", "GNU AGPL v3.0"),
        ("SideSign, AnisetteKit and CodeSignKit by Magesh K, part of SideStore", "Sign-in, anisette and signing in the signer"),
        ("minimuxer and idevice by jkcoxson and the SideStore team, part of SideStore", "Installing on the device itself"),
        ("iSH by Theodore Dubois and contributors, the Linux emulator in Terminal (commit 35bf43d, unchanged, behind Kestrel's own interface)", "GNU GPL v3.0 with the iSH developers' App Store terms"),
        ("Alpine Linux by the Alpine Linux team, the system in Terminal (3.23, unchanged). Each of its packages has its own license", "alpinelinux.org"),
        ("SwiftTerm by Miguel de Icaza and contributors, the screen of Terminal", "MIT License"),
        ("OpenSSL", "Apache License 2.0"),
        ("CydiaSubstrate from ElleKit by Évelyne Bélanger", "BSD License"),
        ("zsign by zhlynn (Feather version)", "Code signing on the device"),
        ("StikJIT", "Mozilla Public License 2.0"),
        ("litehook by opa334", "MIT License"),
        ("CFastFind by Linus Henze", "MIT License"),
        ("xpn: Restoring Dyld Memory Loading", "Technique used to load apps"),
        ("FrontBoardAppLauncher", "Basis of multitasking support"),
        ("libarchive (part of iOS), used by Perch to read repos and .deb packages", "BSD License"),
        ("Madeira by Will Faust and contributors, the engine of Casement, which is a separate download (0.3.23, changed for Kestrel)", "GNU GPL v3.0 or later"),
        ("Wine, part of Casement", "GNU LGPL v2.1 or later"),
        ("FEX-Emu, part of Casement", "MIT License"),
        ("DXMT, part of Casement", "MIT License"),
        ("BCD by thebcd69, parts of Casement. Includes work from BCD by thebcd69 (https://github.com/thebcd69/bcd-games)", "GNU GPL v3.0"),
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
                        Text("Powered by zContainer and LiveContainer").font(.title2.bold())
                        Text("The Apps area of Kestrel OS, which installs and runs real .ipa apps, is zContainer's app desktop, built on LiveContainer's open-source engine.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }

                Section {
                    linkRow("zContainer on GitHub", "Jonny-Zhou/zContainer", KestrelCredits.zContainerRepo)
                    linkRow("Zeus's zContainer", "getzeusapp/LiveContainer", KestrelCredits.zeusRepo)
                    HStack {
                        Text("Version used")
                        Spacer()
                        Text(KestrelCredits.zContainerVersion)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                } header: {
                    Text("zContainer")
                } footer: {
                    Text("The app desktop inside Apps (icons, folders, wallpapers, sources and app launching) is zContainer. Its Home Screen, with the widgets, the widget gallery and the opening animation, is the original by the Zeus team. The engine under it, and the layout that lets icons sit anywhere, are from the version by Jonny (@Jonny-Zhou). LiveContainer's app list, one of the home menus, is LiveContainer's own.")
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

                Section("LiveContainer was created by") {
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

                Section {
                    linkRow("SideStore on GitHub", "SideStore/SideStore", KestrelCredits.sideStoreRepo)
                    linkRow("Source of the build inside Kestrel OS", "LiveContainer/SideStore", KestrelCredits.sideStoreBuildRepo)
                } header: {
                    Text("SideStore")
                } footer: {
                    Text("Kestrel Sign > Home Screen signs and installs apps with SideStore's engine. The way it is hosted inside another app comes from LiveContainer and zContainer.")
                }

                Section("Also includes") {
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
                    Text("zContainer and LiveContainer are free software: you can redistribute them and/or modify them under the terms of the GNU Affero General Public License as published by the Free Software Foundation, version 3. They are distributed WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. Kestrel OS is a modified version of zContainer (changed Dec 25 2026: the Kestrel OS desktop and apps were added on top), and its complete source code is available under the same license. The full license texts of its parts are below.")
                }

                Section {
                    NavigationLink("Full License Texts") { LCAboutView().settingsPageMargins() }
                }

                Section("Kestrel OS") {
                    Text("The Kestrel OS desktop, Liquid Glass design and built-in apps are the Kestrel OS additions on top of zContainer.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Credits")
            .kPage()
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

/// Shown only for an instant: opening "Apps" switches to zContainer's desktop.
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
