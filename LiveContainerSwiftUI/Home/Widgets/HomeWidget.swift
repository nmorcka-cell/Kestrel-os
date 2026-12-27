//  From the original zContainer (Zeus team, GNU AGPL v3.0), put back for Kestrel OS on 2026-12-27.
//
//  HomeWidget.swift
//  LiveContainerSwiftUI
//

import Foundation

/// A widget on the Home Screen: one of iOS's own, which zContainer draws the
/// way iOS does, at one of the sizes iOS offers, or a stack of them, which
/// swipes from one to the next as iOS's Smart Stack does. The layout saves it
/// in its `widgets`, by the id its HomeItem carries.
struct HomeWidget: Codable, Equatable, Sendable {
    /// How big it is.
    var size: HomeWidgetSize
    /// The widgets, top first. More than one makes a stack.
    var kinds: [HomeWidgetKind]

    /// Whether it's a stack of widgets rather than one.
    var isStack: Bool {
        kinds.count > 1
    }
}

/// The sizes iOS offers widgets in.
enum HomeWidgetSize: String, Codable, CaseIterable, Sendable {
    case small
    case medium
    case large

    /// How many of the page's icon places it takes, across and down. Kestrel
    /// OS's pages hold icons and widgets in one grid on the iPad too, so
    /// widgets sit beside icons that are already there.
    var span: (columns: Int, rows: Int) {
        switch self {
        case .small: (2, 2)
        case .medium: (4, 2)
        case .large: (4, 4)
        }
    }

    /// The part of a widget's saved id that names its size.
    var mark: String { "\(span.columns)x\(span.rows)" }

    /// How many places it takes.
    var cellCount: Int {
        span.columns * span.rows
    }
}

/// The widgets zContainer draws: iOS's own, from the apps iOS's Home Screen
/// starts with them for.
enum HomeWidgetKind: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Calendar's Up Next: the day, the date and what's on.
    case calendar
    /// Maps' map of where you are.
    case maps
    /// News' Today: the top stories.
    case news
    /// Photos' featured photos.
    case photos
    /// Reminders' list.
    case reminders

    var id: Self {
        self
    }

    /// The app's name, which shows under the widget on iPhone and in the
    /// widget gallery.
    var title: String {
        switch self {
        case .calendar:
            "zc.widget.calendar".loc
        case .maps:
            "zc.widget.maps".loc
        case .news:
            "zc.widget.news".loc
        case .photos:
            "zc.widget.photos".loc
        case .reminders:
            "zc.widget.reminders".loc
        }
    }

    /// The widget's own name, as the widget gallery shows it under the app's.
    var widgetTitle: String {
        switch self {
        case .calendar:
            "zc.widget.calendar.upNext".loc
        case .maps:
            "zc.widget.maps.map".loc
        case .news:
            "zc.widget.news.today".loc
        case .photos:
            "zc.widget.photos.featured".loc
        case .reminders:
            "zc.widget.reminders.list".loc
        }
    }

    /// What the widget shows, as the widget gallery says under its name.
    var detail: String {
        switch self {
        case .calendar:
            "zc.widget.calendar.detail".loc
        case .maps:
            "zc.widget.maps.detail".loc
        case .news:
            "zc.widget.news.detail".loc
        case .photos:
            "zc.widget.photos.detail".loc
        case .reminders:
            "zc.widget.reminders.detail".loc
        }
    }

    /// The sizes the widget comes in, as iOS offers it.
    var sizes: [HomeWidgetSize] {
        HomeWidgetSize.allCases
    }
}

/// A widget is saved in its item's id, as `z<kinds>-<size>-<uuid>` with the
/// kinds joined by +, like `znews+maps-4x4-...`. Nothing else in the saved
/// layout had to change to bring these widgets back.
extension HomeWidget {
    init?(itemID id: String) {
        guard id.hasPrefix("z") else { return nil }
        let parts = id.dropFirst().split(separator: "-", maxSplits: 2)
        guard parts.count == 3, let size = HomeWidgetSize.allCases.first(where: { $0.mark == parts[1] }) else { return nil }
        let kinds = parts[0].split(separator: "+").compactMap { HomeWidgetKind(rawValue: String($0)) }
        guard !kinds.isEmpty else { return nil }
        self.init(size: size, kinds: kinds)
    }

    /// A new item for this widget.
    func item() -> HomeItem {
        .widget("z\(kinds.map(\.rawValue).joined(separator: "+"))-\(size.mark)-\(UUID().uuidString.lowercased())")
    }

    var title: String { kinds.map(\.title).joined(separator: ", ") }
}

extension HomeItem {
    /// Whether it has the proportions of an iPadOS widget.
    var hasWidgetShape: Bool {
        guard case .widget(let id) = self else { return false }
        return originalWidget != nil || KGuestWidgets.isWidget(id)
    }

    /// One of the original zContainer's widgets, if this is one.
    var originalWidget: HomeWidget? {
        guard case .widget(let id) = self else { return nil }
        return HomeWidget(itemID: id)
    }
}
