//
//  KestrelWidgets.swift
//  Kestrel OS
//
//  Draws the widgets that come with an app you install. iPadOS only runs the
//  widget extensions of apps on its own Home Screen, so nothing asks these for
//  a timeline. This does, inside the app's own process: it opens the app's
//  widget extension as a library, makes each widget the app has, notes the
//  provider and the view that each hands to WidgetKit, asks the provider for a
//  timeline and draws the entries as pictures. Kestrel's Home Screen shows the
//  picture that belongs to the time it is.
//
//  It is its own small framework, opened only when the switch for it is on.
//
import AppIntents
import Foundation
import Intents
import MachO
import SwiftUI
import UIKit
import WidgetKit

// MARK: - What the widgets hand over

/// One widget of the app, as it told WidgetKit about itself.
@MainActor
final class KWWidget {
    let kind: String
    /// Gives the entries from now on, each with a way to make its view.
    let load: (TimelineProviderContext) async -> [KWEntry]

    init(kind: String, load: @escaping (TimelineProviderContext) async -> [KWEntry]) {
        self.kind = kind
        self.load = load
    }
}

struct KWEntry {
    let date: Date
    let view: () -> AnyView
}

@MainActor
enum KWCatch {
    static var widgets: [KWWidget] = []
    /// Backgrounds that views asked for while being drawn. WidgetKit draws
    /// them behind the widget; outside it, SwiftUI leaves them out.
    static var backgrounds: [AnyView] = []

    /// Tells the app's process that the widget's own code runs now, and its
    /// bundle is the main one, or that it's over.
    static var scope: ((Bool) -> Void)?

    static func inside<T>(_ work: () -> T) -> T {
        scope?(true)
        defer { scope?(false) }
        return work()
    }

    static func add(_ widget: KWWidget) {
        if !widgets.contains(where: { $0.kind == widget.kind }) { widgets.append(widget) }
    }
}

/// Only waits so long for a provider, which may be asking the network.
@MainActor
private func patient<T: Sendable>(_ seconds: Double, _ ask: @MainActor (@escaping (T) -> Void) -> Void) async -> T? {
    await withCheckedContinuation { continuation in
        let once = KWOnce { continuation.resume(returning: $0) }
        ask { once.finish($0) }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { once.finish(nil) }
    }
}

private final class KWOnce<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var done: ((T?) -> Void)?
    init(_ done: @escaping (T?) -> Void) { self.done = done }
    func finish(_ value: T?) {
        lock.lock()
        let done = done
        self.done = nil
        lock.unlock()
        done?(value)
    }
}

private struct KWBox<T>: @unchecked Sendable { let value: T }

// MARK: - Standing in for WidgetKit's own functions
//
// The extension's calls to these three initializers are pointed here
// (kestrel_widgets_hooks). Each has the same generic parameters, rules and
// ownership as the original, so it is called the same way. It keeps what it is
// given, then calls the original.

@_silgen_name("kestrel_widgets_static")
@MainActor
public func keepStatic<Content: View, Provider: TimelineProvider>(
    kind: __owned String, provider: __owned Provider, content: __owned @escaping (Provider.Entry) -> Content
) -> StaticConfiguration<Content> {
    KWCatch.add(KWWidget(kind: kind) { context in
        let timeline: KWBox<Timeline<Provider.Entry>>? = await patient(20) { finish in
            KWCatch.inside { provider.getTimeline(in: context) { finish(KWBox(value: $0)) } }
        }
        return (timeline?.value.entries ?? []).map { entry in KWEntry(date: entry.date) { AnyView(content(entry)) } }
    })
    return StaticConfiguration(kind: kind, provider: provider, content: content)
}

@_silgen_name("kestrel_widgets_intent")
@MainActor
public func keepIntent<Intent: INIntent, Content: View, Provider: IntentTimelineProvider>(
    kind: __owned String, intent: Intent.Type, provider: __owned Provider, content: __owned @escaping (Provider.Entry) -> Content
) -> IntentConfiguration<Intent, Content> where Intent == Provider.Intent {
    KWCatch.add(KWWidget(kind: kind) { context in
        let timeline: KWBox<Timeline<Provider.Entry>>? = await patient(20) { finish in
            KWCatch.inside { provider.getTimeline(for: Intent(), in: context) { finish(KWBox(value: $0)) } }
        }
        return (timeline?.value.entries ?? []).map { entry in KWEntry(date: entry.date) { AnyView(content(entry)) } }
    })
    return IntentConfiguration(kind: kind, intent: intent, provider: provider, content: content)
}

@_silgen_name("kestrel_widgets_appintent")
@MainActor
public func keepAppIntent<Intent: WidgetConfigurationIntent, Content: View, Provider: AppIntentTimelineProvider>(
    kind: __owned String, intent: Intent.Type, provider: __owned Provider, content: __owned @escaping (Provider.Entry) -> Content
) -> AppIntentConfiguration<Intent, Content> where Intent == Provider.Intent {
    KWCatch.add(KWWidget(kind: kind) { context in
        let timeline = await provider.timeline(for: Intent(), in: context)
        return timeline.entries.map { entry in KWEntry(date: entry.date) { AnyView(content(entry)) } }
    })
    return AppIntentConfiguration(kind: kind, intent: intent, provider: provider, content: content)
}

extension View {
    @_silgen_name("kestrel_widgets_background_style")
    @MainActor
    public func keepBackground<S: ShapeStyle>(_ style: __owned S, for place: __owned ContainerBackgroundPlacement) -> some View {
        KWCatch.backgrounds.append(AnyView(Rectangle().fill(style)))
        return containerBackground(style, for: place)
    }

    @_silgen_name("kestrel_widgets_background_view")
    @MainActor
    public func keepBackground<V: View>(for place: __owned ContainerBackgroundPlacement, alignment: Alignment, content: () -> V) -> some View {
        KWCatch.backgrounds.append(AnyView(ZStack(alignment: alignment) { content() }))
        return containerBackground(for: place, alignment: alignment, content: content)
    }
}

// MARK: - Finding the widgets

/// Every type in an image that isn't generic, from Swift's own list of them.
private func types(in header: UnsafeRawPointer) -> [Any.Type] {
    var size: UInt = 0
    let mach = header.assumingMemoryBound(to: mach_header_64.self)
    guard let start = getsectiondata(mach, "__TEXT", "__swift5_types", &size) else { return [] }
    var found: [Any.Type] = []
    let base = UnsafeRawPointer(start)
    for offset in stride(from: 0, to: Int(size), by: 4) {
        let place = base + offset
        let relative = Int(place.loadUnaligned(as: Int32.self))
        guard relative & 3 == 0 else { continue }       // only plain, direct entries
        let descriptor = place + relative
        let flags = descriptor.loadUnaligned(as: UInt32.self)
        let isGeneric = flags & 0x80 != 0
        guard !isGeneric, (16...18).contains(flags & 0x1F) else { continue }
        let accessor = Int((descriptor + 12).loadUnaligned(as: Int32.self))
        guard accessor != 0 else { continue }
        typealias Access = @convention(c) (Int) -> UnsafeRawPointer?
        let access = unsafeBitCast(descriptor + 12 + accessor, to: Access.self)
        guard let metadata = access(0) else { continue }
        found.append(unsafeBitCast(metadata, to: Any.Type.self))
    }
    return found
}

@MainActor
private func touch<W: Widget>(_ type: W.Type) {
    _ = type.init().body
}

// MARK: - The question to a provider

@_silgen_name("swift_reflectionMirror_recursiveCount")
private func fieldCount(_: Any.Type) -> Int

private struct KWField {
    var name: UnsafePointer<CChar>?
    var free: (@convention(c) (UnsafePointer<CChar>?) -> Void)?
    var isStrong = false
    var isVar = false
}

@_silgen_name("swift_reflectionMirror_recursiveChildMetadata")
private func fieldType(_: Any.Type, index: Int, fieldMetadata: UnsafeMutablePointer<KWField>) -> Any.Type

@_silgen_name("swift_reflectionMirror_recursiveChildOffset")
private func fieldOffset(_: Any.Type, index: Int) -> Int

/// WidgetKit has no public way to make this, so it is filled in by the names
/// of its parts. Nil when this iPadOS doesn't name them.
private func context(family: WidgetFamily, size: CGSize, isPreview: Bool, log: (String) -> Void) -> TimelineProviderContext? {
    typealias C = TimelineProviderContext
    let raw = UnsafeMutableRawPointer.allocate(byteCount: max(MemoryLayout<C>.size, 1), alignment: MemoryLayout<C>.alignment)
    raw.initializeMemory(as: UInt8.self, repeating: 0, count: MemoryLayout<C>.size)
    var filled = Set<String>()
    for index in 0..<fieldCount(C.self) {
        var field = KWField()
        let type = fieldType(C.self, index: index, fieldMetadata: &field)
        let name = field.name.map { String(cString: $0) } ?? ""
        field.free?(field.name)
        let place = raw + fieldOffset(C.self, index: index)
        log("context.\(name): \(type) at \(place - raw)")
        if type == WidgetFamily.self { place.initializeMemory(as: WidgetFamily.self, repeating: family, count: 1); filled.insert("family") }
        else if type == CGSize.self { place.initializeMemory(as: CGSize.self, repeating: size, count: 1); filled.insert("size") }
        else if type == Bool.self { place.initializeMemory(as: Bool.self, repeating: isPreview, count: 1); filled.insert("preview") }
        else if type == C.EnvironmentVariants.self { fillVariants(place, log: log); filled.insert("variants") }
    }
    guard filled.isSuperset(of: ["family", "size"]) else { return nil }
    // Left allocated on purpose: its parts may not be real enough to let go of.
    return raw.assumingMemoryBound(to: C.self).pointee
}

private func fillVariants(_ place: UnsafeMutableRawPointer, log: (String) -> Void) {
    typealias V = TimelineProviderContext.EnvironmentVariants
    for index in 0..<fieldCount(V.self) {
        var field = KWField()
        let type = fieldType(V.self, index: index, fieldMetadata: &field)
        let name = field.name.map { String(cString: $0) } ?? ""
        field.free?(field.name)
        log("context.variants.\(name): \(type)")
        func empty<K, W>(_: [K: W].Type) { (place + fieldOffset(V.self, index: index)).initializeMemory(as: [K: W].self, repeating: [:], count: 1) }
        if let type = type as? any KWEmptyDictionary.Type { type.write(to: place + fieldOffset(V.self, index: index)) }
        else if let type = type as? any KWEmptyArray.Type { type.write(to: place + fieldOffset(V.self, index: index)) }
    }
}

private protocol KWEmptyDictionary { static func write(to place: UnsafeMutableRawPointer) }
extension Dictionary: KWEmptyDictionary {
    static func write(to place: UnsafeMutableRawPointer) { place.initializeMemory(as: Self.self, repeating: [:], count: 1) }
}
private protocol KWEmptyArray { static func write(to place: UnsafeMutableRawPointer) }
extension Array: KWEmptyArray {
    static func write(to place: UnsafeMutableRawPointer) { place.initializeMemory(as: Self.self, repeating: [], count: 1) }
}

// MARK: - Drawing

private struct KWFamilyKey: EnvironmentKey { static let defaultValue = WidgetFamily.systemSmall }

extension EnvironmentValues {
    /// What a widget's views get when they ask for `widgetFamily`, which only
    /// WidgetKit itself can set. hooks.c points them here.
    public var kestrelFamily: WidgetFamily { self[KWFamilyKey.self] }

    fileprivate var kestrelFamilyToSet: WidgetFamily {
        get { self[KWFamilyKey.self] }
        set { self[KWFamilyKey.self] = newValue }
    }
}

@MainActor
private func draw(_ entry: KWEntry, family: WidgetFamily, size: CGSize, isDark: Bool) -> Data? {
    let radius = 22.0
    func render(_ view: some View) -> UIImage? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(size)
        return renderer.uiImage
    }
    func dressed(_ view: AnyView, padded: Bool) -> some View {
        view
            .padding(padded ? 16 : 0)
            .frame(width: size.width, height: size.height)
            .environment(\.kestrelFamilyToSet, family)
            .environment(\.colorScheme, isDark ? .dark : .light)
    }
    // Once to learn the background, then with it behind.
    KWCatch.backgrounds = []
    _ = render(dressed(entry.view(), padded: false))
    let background = KWCatch.backgrounds.last
    let image = render(
        ZStack {
            (isDark ? Color(white: 0.11) : Color.white)
            if let background {
                background.frame(width: size.width, height: size.height).environment(\.colorScheme, isDark ? .dark : .light)
            }
            // Since iOS 17, WidgetKit keeps a margin around what's inside.
            dressed(entry.view(), padded: background != nil)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
    )
    return image?.pngData()
}

// MARK: - The whole job

@MainActor
enum KWJob {
    static let sizes: [(WidgetFamily, String, CGSize)] = [
        (.systemSmall, "2x2", CGSize(width: 170, height: 170)),
        (.systemMedium, "4x2", CGSize(width: 364, height: 170)),
        (.systemLarge, "4x4", CGSize(width: 364, height: 382))
    ]

    /// Draws every widget of an opened extension into `folder`, with a list
    /// of what is there in widgets.json.
    static func run(header: UnsafeRawPointer, folder: URL, log: @escaping (String) -> Void) async -> Int {
        for type in types(in: header) {
            guard let widget = type as? any Widget.Type else { continue }
            log("widget type \(type)")
            KWCatch.inside { touch(widget) }
        }
        log("\(KWCatch.widgets.count) widgets")
        var list: [[String: Any]] = []
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        for (number, widget) in KWCatch.widgets.enumerated() {
            var pictures: [String: [[String: Any]]] = [:]
            for (family, mark, size) in sizes {
                guard let context = context(family: family, size: size, isPreview: false, log: log) else {
                    log("no context on this iPadOS")
                    return 0
                }
                let entries = await widget.load(context)
                log("\(widget.kind) \(mark): \(entries.count) entries")
                // The one that counts now, and those of the next day.
                let now = Date()
                let first = entries.lastIndex { $0.date <= now } ?? 0
                for (index, entry) in entries.dropFirst(first).prefix(12).enumerated() where entry.date.timeIntervalSince(now) < 86400 {
                    for isDark in [false, true] {
                        guard let png = KWCatch.inside({ draw(entry, family: family, size: size, isDark: isDark) }) else { continue }
                        let name = "\(number)-\(mark)-\(index)\(isDark ? "-dark" : "").png"
                        try? png.write(to: folder.appendingPathComponent(name), options: .atomic)
                        if !isDark { pictures[mark, default: []].append(["date": entry.date.timeIntervalSince1970, "file": name]) }
                    }
                    await Task.yield()
                }
            }
            list.append(["kind": widget.kind, "pictures": pictures])
        }
        let info: [String: Any] = ["made": Date().timeIntervalSince1970, "widgets": list]
        if let data = try? JSONSerialization.data(withJSONObject: info) {
            try? data.write(to: folder.appendingPathComponent("widgets.json"), options: .atomic)
        }
        return list.count
    }
}

/// Draws the widgets of an extension that is already opened. Call it on the
/// main thread; `done` gets how many widgets there were.
@_cdecl("kestrel_widgets_draw")
public func kestrelWidgetsDraw(_ header: UnsafeRawPointer, _ folder: UnsafePointer<CChar>, _ log: (@convention(c) (UnsafePointer<CChar>) -> Void)?,
                               _ scope: (@convention(c) (Bool) -> Void)?, _ done: (@convention(c) (Int32) -> Void)?) {
    let folder = URL(fileURLWithPath: String(cString: folder), isDirectory: true)
    let header = KWBox(value: header)
    Task { @MainActor in
        KWCatch.widgets = []
        KWCatch.scope = { scope?($0) }
        let count = await KWJob.run(header: header.value, folder: folder) { text in text.withCString { log?($0) } }
        done?(Int32(count))
    }
}
