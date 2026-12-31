// Icon Lab • 2026-12-31
// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import UniformTypeIdentifiers

@available(iOS 26.0, *)
enum InkPair: String, CaseIterable, Identifiable {
    case sky = "Sky", reef = "Reef", berry = "Berry", sunset = "Sunset", dusk = "Dusk", graphite = "Graphite"
    var id: String { rawValue }
    var colors: [Color] {
        let pair: [UInt32]
        switch self {
        case .sky: pair = [0x62EAFFFF, 0x2441E3FF]
        case .reef: pair = [0x65F3B1FF, 0x00656BFF]
        case .berry: pair = [0xFF95D2FF, 0xA21776FF]
        case .sunset: pair = [0xFFCF70FF, 0xF04929FF]
        case .dusk: pair = [0xBA8EFFFF, 0x47209FFF]
        case .graphite: pair = [0x657389FF, 0x0D1221FF]
        }
        return pair.map(PixelGrid.swatch)
    }
    var paint: LinearGradient {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

@available(iOS 26.0, *)
struct IconArtwork: View {
    var pair: InkPair
    var glyph: String
    var initials: String
    var fraction: CGFloat
    var shine: Bool
    var size: CGFloat
    var body: some View {
        ZStack {
            Rectangle().fill(pair.paint)
            if shine {
                Circle().fill(.white.opacity(0.12)).frame(width: size * 1.38, height: size * 1.38)
                    .offset(x: size * -0.34, y: size * -0.68)
                Circle().stroke(.white.opacity(0.13), lineWidth: size * 0.022)
                    .frame(width: size * 1.22, height: size * 1.22)
                    .offset(x: size * 0.33, y: size * 0.60)
            }
            Group {
                if initials.isEmpty {
                    Image(systemName: glyph)
                        .resizable().scaledToFit()
                        .symbolRenderingMode(.monochrome)
                        .fontWeight(.semibold)
                } else {
                    Text(verbatim: initials)
                        .font(.system(size: size * fraction, weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.22)
                }
            }
            .foregroundStyle(.white)
            .frame(width: size * fraction, height: size * fraction)
            .shadow(color: .black.opacity(0.19), radius: size * 0.022, y: size * 0.022)
        }
        .frame(width: size, height: size)
        .clipped()
    }
}

@available(iOS 26.0, *)
struct IconLabApp: View {
    private static let symbols = [
        "swift", "star.fill", "gamecontroller.fill", "heart.fill", "pawprint.fill", "globe.americas.fill",
        "bolt.fill", "sparkles", "leaf.fill", "paperplane.fill", "paintpalette.fill", "photo.fill",
        "moon.fill", "sun.max.fill", "cloud.rain.fill", "cloud.fill", "folder.fill", "books.vertical.fill",
        "pencil.and.ruler.fill", "camera.fill", "envelope.fill", "scribble.variable", "cube.fill", "flame.fill"
    ]
    @AppStorage("kestrel.creative.lab.pair") private var pair = InkPair.dusk
    @AppStorage("kestrel.creative.lab.glyph") private var glyph = "star.fill"
    @AppStorage("kestrel.creative.lab.size") private var size = 0.54
    @AppStorage("kestrel.creative.lab.shine") private var shine = true
    @AppStorage("kestrel.creative.lab.letters") private var letters = ""
    @State private var applying = false
    @State private var saving = false
    @State private var export: CreativePNG?
    @State private var message: String?

    private func artwork(_ side: CGFloat) -> IconArtwork {
        IconArtwork(pair: pair, glyph: glyph, initials: String(letters.trimmingCharacters(in: .whitespacesAndNewlines).prefix(3)),
                    fraction: min(0.76, max(0.3, size)), shine: shine, size: side)
    }

    private func render() -> Data? {
        let image = ImageRenderer(content: artwork(512))
        image.scale = 2
        image.isOpaque = true
        return image.uiImage?.pngData()
    }

    private var preview: some View {
        VStack(spacing: 18) {
            HStack(alignment: .bottom, spacing: 16) {
                artwork(144).clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                artwork(52).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .shadow(color: pair.colors[1].opacity(0.27), radius: 14, y: 9)
            .padding(.vertical, 15)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Preview in two sizes")
            Button {
                applying = true
            } label: {
                Label("Use on Home Screen", systemImage: "square.grid.2x2.fill")
                    .frame(maxWidth: .infinity, minHeight: 29)
            }
            .buttonStyle(.borderedProminent)
            Button {
                guard let png = render() else { message = "Couldn’t draw this icon."; return }
                export = CreativePNG(png)
                saving = true
            } label: {
                Label("Export PNG", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: 29)
            }
            .buttonStyle(.bordered)
        }.frame(maxWidth: 315)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Background").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 39, maximum: 60), spacing: 6)], spacing: 8) {
                ForEach(InkPair.allCases) { ink in
                    Button { pair = ink } label: {
                        Circle().fill(ink.paint)
                            .frame(width: 35, height: 35)
                            .overlay { if pair == ink { Image(systemName: "checkmark").bold().foregroundStyle(.white) } }
                            .padding(3)
                            .overlay(Circle().stroke(.primary, lineWidth: pair == ink ? 2 : 0))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(ink.rawValue)
                    .accessibilityAddTraits(pair == ink ? .isSelected : [])
                }
            }
            Toggle("Gloss", isOn: $shine)
            Divider()
            Text("Symbol or initials").font(.headline)
            TextField("Up to three characters", text: $letters)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .onChange(of: letters) { _, value in if value.count > 3 { letters = String(value.prefix(3)) } }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44, maximum: 63), spacing: 7)], spacing: 7) {
                ForEach(Self.symbols, id: \.self) { name in
                    let selected = glyph == name && letters.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    Button { letters = ""; glyph = name } label: {
                        Image(systemName: name)
                            .font(.title3)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(selected ? Color.white : Color.primary)
                            .background {
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(selected ? AnyShapeStyle(pair.paint) : AnyShapeStyle(.quaternary))
                            }
                    }.buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            HStack {
                Image(systemName: "textformat.size.smaller")
                Slider(value: $size, in: 0.30...0.76).accessibilityLabel("Symbol size")
                Image(systemName: "textformat.size.larger")
            }
        }
        .kCard()
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                if geometry.size.width > 675 {
                    HStack(alignment: .top, spacing: 28) {
                        preview.frame(width: min(geometry.size.width * 0.38, 315)).padding(.top, 24)
                        editor.frame(maxWidth: 480)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                } else {
                    VStack(spacing: 22) { preview; editor }
                        .frame(maxWidth: 490)
                        .frame(maxWidth: .infinity)
                        .padding(16)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .sheet(isPresented: $applying) {
            CreativeIconChooser(makePNG: render)
        }
        .fileExporter(isPresented: $saving, document: export, contentType: .png, defaultFilename: "Icon Lab") { result in
            if case .failure(let reason) = result { message = reason.localizedDescription }
            export = nil
        }
        .alert("Icon Lab", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: { Text(message ?? "") }
    }
}

@available(iOS 26.0, *)
extension AppID {
    /// Vector artwork scales from the dock through the switcher without bitmap assets.
    var creativeInk: InkPair? {
        switch self {
        case .pixelPad: .sky
        case .iconLab: .dusk
        case .sketchPad: .reef
        case .focusRoom: .sunset
        case .webApps: .graphite
        default: nil
        }
    }
}
