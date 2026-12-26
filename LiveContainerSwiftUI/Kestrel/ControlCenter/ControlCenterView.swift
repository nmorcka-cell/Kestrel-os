import SwiftUI

/// Control Center: pages of glass controls that drop down from the top right
/// corner. Press and hold, or tap Edit, to move, resize, add and remove them.
@available(iOS 26.0, *)
struct ControlCenterView: View {
    @EnvironmentObject private var os: OSState
    @ObservedObject private var store = KControlCenterStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: UUID?
    @State private var isEditing = false
    @State private var adding = false
    @State private var drag = 0.0

    private var shownPage: KControlPage { store.pages.first { $0.id == page } ?? store.pages[0] }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Rectangle()
                .fill(.black.opacity(isEditing ? 0.5 : 0.28))
                .ignoresSafeArea()
                .onTapGesture {
                    if isEditing { setEditing(false) } else { os.toggleControlCenter(false) }
                }
                .accessibilityLabel(isEditing ? "Finish editing" : "Close Control Center")
                .accessibilityAddTraits(.isButton)

            VStack(spacing: 14) {
                pager
                bottomBar
            }
            .frame(maxWidth: 420)
            .padding(.top, 36)
            .padding(.bottom, 16)
            .offset(y: min(0, drag))
            .simultaneousGesture(pushAway, including: isEditing ? .subviews : .all)
        }
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
        .onAppear {
            if os.editControlCenter {
                os.editControlCenter = false
                setEditing(true)
            }
        }
        .sheet(isPresented: $adding) {
            KControlGallery(page: shownPage)
        }
    }

    private var pager: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(store.pages) { page in
                    KControlPageView(page: page, isEditing: isEditing) { setEditing(true) }
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive, axis: .horizontal) { [reduceMotion] view, phase in
                            view
                                .scaleEffect(phase.isIdentity || reduceMotion ? 1 : 0.88)
                                .opacity(phase.isIdentity ? 1 : 0.3)
                        }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $page)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private var bottomBar: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 2) {
                    ForEach(store.pages) { item in
                        Button {
                            withAnimation(.smooth) { page = item.id }
                        } label: {
                            Image(systemName: item.symbol)
                                .font(.subheadline.weight(.semibold))
                                .opacity(item.id == shownPage.id ? 1 : 0.45)
                                .frame(width: 40, height: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Page \((store.pages.firstIndex(of: item) ?? 0) + 1)")
                        .accessibilityAddTraits(item.id == shownPage.id ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 6)
                .kestrelGlass(Capsule())

                if isEditing {
                    barButton("Add a Control", "plus") { adding = true }
                    pageMenu
                }
                barButton(isEditing ? "Done" : "Edit Controls", isEditing ? "checkmark" : "slider.horizontal.3") { setEditing(!isEditing) }
            }
            .buttonStyle(.plain)
        }
    }

    private func barButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            KDevice.tap()
            action()
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .kestrelGlass(Circle(), interactive: true)
    }

    private var pageMenu: some View {
        Menu {
            Button("Add a Page", systemImage: "plus.rectangle.on.rectangle") {
                store.addPage()
                withAnimation(.smooth) { page = store.pages.last?.id }
            }
            .disabled(store.pages.count >= KControlCenterStore.maxPages)
            Button("Remove This Page", systemImage: "trash", role: .destructive) { store.removePage(shownPage.id) }
                .disabled(store.pages.count < 2)
            Divider()
            Button("Reset Control Center", systemImage: "arrow.counterclockwise") { store.reset() }
        } label: {
            Label("Pages", systemImage: "ellipsis")
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .kestrelGlass(Circle(), interactive: true)
    }

    private var pushAway: some Gesture {
        DragGesture(minimumDistance: 25)
            .onChanged { value in
                if value.translation.height < 0 && abs(value.translation.height) > abs(value.translation.width) * 1.4 {
                    drag = value.translation.height
                }
            }
            .onEnded { value in
                if drag < 0 && value.translation.height < -110 { os.toggleControlCenter(false) }
                withAnimation(.spring) { drag = 0 }
            }
    }

    private func setEditing(_ on: Bool) {
        guard isEditing != on else { return }
        KDevice.tap(.medium)
        withAnimation(.snappy) { isEditing = on }
    }
}

/// The controls on one page.
@available(iOS 26.0, *)
struct KControlPageView: View {
    let page: KControlPage
    let isEditing: Bool
    let beginEditing: () -> Void

    @ObservedObject private var store = KControlCenterStore.shared

    var body: some View {
        ScrollView {
            GlassEffectContainer(spacing: 10) {
                KTileLayout(spacing: 12) {
                    ForEach(page.tiles) { tile in
                        cell(tile)
                            .layoutValue(key: KTileLayout.Span.self, value: .init(columns: tile.size.columns, rows: tile.size.rows))
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            if page.tiles.isEmpty {
                ContentUnavailableView("Empty Page", systemImage: "square.dashed", description: Text("Tap Edit, then + to add controls."))
            }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder
    private func cell(_ tile: KControlTile) -> some View {
        if isEditing {
            KTileView(tile: tile)
                .allowsHitTesting(false)
                .overlay { Color.clear.contentShape(Rectangle()) }
                .draggable(tile.id.uuidString) {
                    KTileView(tile: tile)
                        .environmentObject(OSState.shared)
                        .frame(width: tile.size.columns == 1 ? 80 : 172, height: tile.size.rows == 1 ? 80 : 172)
                }
                .dropDestination(for: String.self) { items, _ in
                    guard let id = items.first.flatMap(UUID.init(uuidString:)) else { return false }
                    store.move(id, onto: tile.id)
                    return true
                }
                .overlay(alignment: .topLeading) {
                    badge("Remove \(tile.control.name)", "minus") { store.remove(tile.id) }
                        .offset(x: -6, y: -6)
                }
                .overlay(alignment: .bottomTrailing) {
                    if tile.control.sizes.count > 1 {
                        badge("Resize \(tile.control.name)", "arrow.up.left.and.arrow.down.right") { store.resize(tile.id) }
                            .offset(x: 6, y: 6)
                    }
                }
        } else {
            KTileView(tile: tile)
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.7).onEnded { _ in beginEditing() })
        }
    }

    private func badge(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            KDevice.tap()
            action()
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.caption.bold())
                .foregroundStyle(.black)
                .frame(width: 26, height: 26)
                .background(.white, in: .circle)
                .contentShape(Rectangle().inset(by: -9))
        }
        .buttonStyle(.plain)
    }
}

/// Every control that can go on a page, to pick from.
@available(iOS 26.0, *)
struct KControlGallery: View {
    let page: KControlPage

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = KControlCenterStore.shared
    @State private var query = ""

    var body: some View {
        // The page as it is now, not as it was when the sheet opened.
        let used = Set((store.pages.first { $0.id == page.id } ?? page).tiles.map(\.control))
        let shown = KControl.allCases.filter { query.isEmpty || $0.name.localizedStandardContains(query) }
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 14)], spacing: 18) {
                    ForEach(shown) { control in
                        Button {
                            KDevice.tap()
                            store.add(control, to: page.id)
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: control.symbol)
                                    .font(.title2.weight(.semibold))
                                    .frame(width: 64, height: 64)
                                    .background(.quaternary, in: .circle)
                                    .overlay(alignment: .topTrailing) {
                                        Image(systemName: used.contains(control) ? "checkmark.circle.fill" : "plus.circle.fill")
                                            .symbolRenderingMode(.palette)
                                            .foregroundStyle(.white, .green)
                                    }
                                Text(control.name).font(.caption).multilineTextAlignment(.center).lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, minHeight: 104, alignment: .top)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityHint(used.contains(control) ? "Already on this page. Adds another." : "Adds it to this page")
                    }
                }
                .padding(20)
            }
            .searchable(text: $query, prompt: "Search Controls")
            .navigationTitle("Add a Control")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .environment(\.colorScheme, .dark)
        .presentationDetents([.medium, .large])
    }
}
