//
//  KDropApp.swift
//  Kestrel OS
//
//  Dropzone: files to and from any phone or computer on the same Wi-Fi.
//
import CoreImage.CIFilterBuiltins
import SwiftUI

@available(iOS 26.0, *)
struct KDropApp: View {
    @EnvironmentObject private var os: OSState
    @ObservedObject private var server = KDropServer.shared
    @AppStorage("app.drop.folder") private var folder = "Dropzone"
    @Environment(\.scenePhase) private var scenePhase

    private var isOn: Bool { server.state == .on || server.state == .starting }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 16) {
                        if let address = server.address, server.state == .on {
                            if let code = Self.qr(address) {
                                Image(uiImage: code).interpolation(.none).resizable().scaledToFit().frame(width: 190, height: 190)
                                    .padding(12).background(.white, in: .rect(cornerRadius: 22))
                                    .accessibilityLabel("QR code for \(address)")
                            }
                            Text(address).font(.title3.weight(.semibold).monospaced()).textSelection(.enabled)
                            VStack(spacing: 2) {
                                Text("PIN").font(.caption).foregroundStyle(.secondary)
                                Text(server.pin).font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit().kerning(6)
                            }
                            .accessibilityElement(children: .combine)
                            Text("Scan the code or type the address on the other device, then the PIN.")
                                .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        } else {
                            KSymbolTile(symbol: "wifi", color: .cyan, size: 72)
                            Text("Send files between this iPad and any phone or computer on the same Wi-Fi. The other device only needs a web browser.")
                                .foregroundStyle(.secondary).multilineTextAlignment(.center)
                            if case .failed(let reason) = server.state { Text(reason).foregroundStyle(.red).multilineTextAlignment(.center) }
                        }
                        Button(isOn ? "Turn Off" : "Turn On") {
                            if isOn { server.stop() } else { server.start(folder: target) }
                        }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                        .tint(isOn ? .red : .accentColor)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                Section {
                    Picker("Share", selection: $folder) {
                        Text("Dropzone Folder").tag("Dropzone")
                        Text("All of Kestrel Files").tag("")
                    }
                    .disabled(isOn)
                    Toggle("Only Send, Don't Receive", isOn: $server.isReadOnly)
                    Button("Show in Files", systemImage: "folder") { os.open(.files) }
                } footer: {
                    Text("It works while Kestrel OS is on the screen. What is sent isn't encrypted, so use it on Wi-Fi you trust, and turn it off when you're done.")
                }
                if !server.events.isEmpty {
                    Section("Just Now") {
                        ForEach(server.events) { event in
                            Label { LabeledContent(event.text) { Text(event.date, style: .time) } } icon: { Image(systemName: event.symbol) }
                        }
                    }
                }
            }
            .navigationTitle("Dropzone")
            .kPage()
        }
        .alert("Words From the Other Device", isPresented: Binding(get: { server.received != nil }, set: { if !$0 { server.received = nil } })) {
            Button("Copy") { UIPasteboard.general.string = server.received; server.received = nil }
            Button("Close", role: .cancel) { server.received = nil }
        } message: {
            Text(String((server.received ?? "").prefix(600)))
        }
        .onDisappear { server.stop() }
        .onChange(of: scenePhase) { _, phase in
            // iPadOS closes the connection in the background anyway.
            if phase == .background { server.stop() }
        }
    }

    private var target: URL { folder.isEmpty ? KStore.folder("Files") : KStore.folder("Files/Dropzone") }

    static func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let image = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let picture = CIContext().createCGImage(image, from: image.extent) else { return nil }
        return UIImage(cgImage: picture)
    }
}
