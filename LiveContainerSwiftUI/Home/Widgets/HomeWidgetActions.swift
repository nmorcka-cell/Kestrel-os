//
//  HomeWidgetActions.swift
//  Kestrel OS
//
//  Adding, resizing and stacking the original zContainer's widgets in Kestrel
//  OS's layout, and its opening zoom.
//
import SwiftUI

extension HomeScreenModel {
    /// Adds a widget to the page showing, or the first page with room, and
    /// turns to it.
    func addWidget(_ widget: HomeWidget) {
        let item = widget.item()
        var updated = layout
        if let place = updated.firstFreePlace(onPage: page ?? 0, span: item.gridSpan) {
            updated.insertAtPlace(item, page: page ?? 0, place: place)
        } else {
            updated.append(item)
        }
        updated.removeEmptyPages()
        isAddingWidget = false
        withAnimation(HomeDesign.reflow) {
            layout = updated
        }
        if let target = updated.slot(of: item)?.page {
            page = target
        }
        HomeLayoutStorage.save(updated)
    }

    /// Swaps a widget for another size or stack, where it is. Icons move to
    /// make room when they have to.
    func replaceWidget(_ item: HomeItem, with widget: HomeWidget) {
        guard case .page(let page, let index)? = layout.slot(of: item), layout.places.indices.contains(page),
              layout.places[page].indices.contains(index) else {
            return
        }
        let place = layout.places[page][index]
        var updated = layout
        updated.remove(item)
        updated.insertAtLandingPlace(widget.item(), page: page, place: place)
        updated.removeEmptyPages()
        withAnimation(HomeDesign.reflow) {
            layout = updated
        }
        clampPage()
        HomeLayoutStorage.save(updated)
    }

    /// Opens the Kestrel app that goes with a widget, outside edit mode.
    func openAppOfWidget(_ id: String) {
        guard let kind = HomeWidget(itemID: id)?.kinds.first else {
            return
        }
        switch kind {
        case .calendar: KestrelHomeApps.open("calendar")
        case .maps: KestrelHomeApps.open("maps")
        case .photos: KestrelHomeApps.open("photos")
        case .reminders: KestrelHomeApps.open("reminders")
        case .news: break
        }
    }

    // MARK: Opening zoom

    /// Plays the launch zoom and returns when it has filled the screen, or
    /// after a second if the zoom can't show.
    func playLaunchZoom(_ zoom: HomeLaunchZoom) async {
        guard !KestrelHomeApps.isEnabled || KHomeMenu.current == .zcontainer else {
            return
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            if self?.launchZoom?.id == zoom.id {
                self?.launchZoomDidFinish()
            }
            // zContainer quits as the app opens. If it's still here after a
            // few seconds, the launch didn't happen, so the Home Screen
            // comes back.
            try? await Task.sleep(for: .seconds(3))
            if self?.launchZoom?.id == zoom.id {
                self?.launchZoom = nil
            }
        }
        await withCheckedContinuation { continuation in
            launchZoomContinuation?.resume()
            launchZoomContinuation = continuation
            launchZoom = zoom
        }
    }

    /// Lets the launch go ahead once the zoom has filled the screen.
    func launchZoomDidFinish() {
        launchZoomContinuation?.resume()
        launchZoomContinuation = nil
    }
}

/// The part of a widget's menu for its size and what's stacked in it.
struct HomeOriginalWidgetMenu: View {
    let item: HomeItem
    let widget: HomeWidget

    @Environment(HomeScreenModel.self) private var model

    var body: some View {
        Picker("Size", systemImage: "arrow.up.left.and.arrow.down.right", selection: Binding(get: { widget.size }, set: { size in
            var changed = widget
            changed.size = size
            if changed != widget { model.replaceWidget(item, with: changed) }
        })) {
            Text("Small").tag(HomeWidgetSize.small)
            Text("Medium").tag(HomeWidgetSize.medium)
            Text("Large").tag(HomeWidgetSize.large)
        }
        .pickerStyle(.menu)
        Menu("Stack", systemImage: "square.stack") {
            ForEach(HomeWidgetKind.allCases) { kind in
                Toggle(kind.title, isOn: Binding(get: { widget.kinds.contains(kind) }, set: { isOn in
                    var changed = widget
                    changed.kinds.removeAll { $0 == kind }
                    if isOn { changed.kinds.append(kind) }
                    if !changed.kinds.isEmpty { model.replaceWidget(item, with: changed) }
                }))
            }
        }
    }
}
