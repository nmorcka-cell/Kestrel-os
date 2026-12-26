import SwiftUI

/// A folder in the App Library: three big icons that open their apps, and a
/// small group that opens the folder.
@available(iOS 26.0, *)
struct KLibraryFolderTile: View {
    let folder: KLibraryFolder
    let zoom: Namespace.ID
    let isOpen: Bool
    let open: (KLibraryApp) -> Void
    let expand: () -> Void

    /// Four or fewer apps all fit as big icons.
    private var big: [KLibraryApp] { Array(folder.apps.prefix(folder.apps.count <= 4 ? 4 : 3)) }
    private var small: [KLibraryApp] { folder.apps.count <= 4 ? [] : Array(folder.apps.dropFirst(3).prefix(4)) }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let gap = geo.size.width * 0.08
                let icon = (geo.size.width - gap * 3) / 2
                Grid(horizontalSpacing: gap, verticalSpacing: gap) {
                    GridRow {
                        cell(0, size: icon)
                        cell(1, size: icon)
                    }
                    GridRow {
                        cell(2, size: icon)
                        if small.isEmpty { cell(3, size: icon) } else { more(size: icon) }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .aspectRatio(1, contentMode: .fit)
            .contentShape(.rect(cornerRadius: 34))
            .onTapGesture(perform: expand)
            .kestrelGlass(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .matchedGeometryEffect(id: folder.id, in: zoom, isSource: !isOpen)
            .opacity(isOpen ? 0 : 1)

            Text(folder.name)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(folder.name), \(folder.apps.count) apps")
    }

    @ViewBuilder
    private func cell(_ index: Int, size: Double) -> some View {
        if index < big.count {
            let app = big[index]
            Button { open(app) } label: { KLibraryIcon(app: app, size: size) }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(app.name)
        } else {
            Color.clear.frame(width: size, height: size)
        }
    }

    private func more(size: Double) -> some View {
        let gap = size * 0.1
        let icon = (size - gap) / 2
        return Button(action: expand) {
            LazyVGrid(columns: [GridItem(.fixed(icon), spacing: gap), GridItem(.fixed(icon), spacing: gap)], spacing: gap) {
                ForEach(small) { KLibraryIcon(app: $0, size: icon) }
            }
            .frame(width: size, height: size, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Show all \(folder.apps.count) apps in \(folder.name)")
    }
}

/// An open App Library folder, grown out of its tile.
@available(iOS 26.0, *)
struct KLibraryFolderPanel: View {
    let folder: KLibraryFolder
    let zoom: Namespace.ID
    let open: (KLibraryApp) -> Void
    let close: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.001)
                .ignoresSafeArea()
                .onTapGesture(perform: close)
                .accessibilityLabel("Close folder")
                .accessibilityAddTraits(.isButton)
            VStack(spacing: 18) {
                Text(folder.name).font(.title.bold())
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 16)], spacing: 20) {
                        ForEach(folder.apps) { app in
                            Button { open(app) } label: {
                                VStack(spacing: 7) {
                                    KLibraryIcon(app: app, size: 64)
                                    Text(app.name).font(.caption).lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                    .padding(24)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxWidth: 560, maxHeight: 520)
                .fixedSize(horizontal: false, vertical: folder.apps.count <= 12)
                .clipShape(.rect(cornerRadius: 40))
                .kestrelGlass(RoundedRectangle(cornerRadius: 40, style: .continuous))
                .matchedGeometryEffect(id: folder.id, in: zoom)
            }
            .padding(24)
        }
        .transition(.opacity)
    }
}
