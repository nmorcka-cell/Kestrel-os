import SwiftUI

@available(iOS 26.0, *)
struct SystemApp: View {
    @EnvironmentObject private var os: OSState
    @AppStorage(SettingsKey.deviceName) private var deviceName = "Kestrel"

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        KestrelLogo(size: 90)
                        Text("Kestrel OS").font(.title.bold())
                        Text("Version 3.1 (Build K26 zC)").foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }

                Section("This Device") {
                    row("Name", deviceName)
                    row("Hardware", UIDevice.current.model)
                    row("Host system", "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        row("Uptime", TimeText.duration(context.date.timeIntervalSince(SystemClock.launchDate), hundredths: false))
                    }
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        row("Battery", "\(Int(FakeBattery.level(at: context.date) * 100))%")
                    }
                }

                Section("Storage") {
                    VStack(alignment: .leading, spacing: 8) {
                        GeometryReader { geo in
                            HStack(spacing: 0) {
                                Rectangle().fill(Color.orange).frame(width: geo.size.width * 0.22)
                                Rectangle().fill(Color.pink).frame(width: geo.size.width * 0.12)
                                Rectangle().fill(Color.blue).frame(width: geo.size.width * 0.18)
                                Rectangle().fill(Color(.systemGray4))
                            }
                        }
                        .frame(height: 14)
                        .clipShape(Capsule())
                        HStack(spacing: 14) {
                            legend(.orange, "Apps")
                            legend(.pink, "Sketches")
                            legend(.blue, "System")
                        }
                        .font(.caption)
                        Text("33.3 GB of 64 GB used (pretend)").font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("Installed Apps") {
                    ForEach(AppID.allCases) { app in
                        Button {
                            os.open(app)
                        } label: {
                            HStack(spacing: 12) {
                                AppIcon(app: app, size: 30)
                                Text(app.name).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                        }
                    }
                }

                Section {
                    Button {
                        os.open(.apps)
                    } label: {
                        Label("Open Apps (run real .ipa apps)", systemImage: "square.stack.3d.up.fill")
                    }
                    Button {
                        os.open(.credits)
                    } label: {
                        Label("Credits and licenses", systemImage: "heart.text.square")
                    }
                } footer: {
                    Text("Real apps run with zContainer by Jonny, built on LiveContainer by Duy Tran Khanh, hugeBlack and contributors (GNU AGPL v3.0).")
                }

                Section {
                    Button {
                        os.boot()
                    } label: {
                        Label("Restart Kestrel OS", systemImage: "power")
                    }
                } footer: {
                    Text("Kestrel OS is a pretend operating system that runs as an app.")
                }
            }
            .navigationTitle("System")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary).monospacedDigit()
        }
    }

    private func legend(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title)
        }
    }
}
