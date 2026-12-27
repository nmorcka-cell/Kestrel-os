// A widget extension like the ones apps come with, to test KestrelWidgets on.
import AppIntents
import SwiftUI
import WidgetKit

struct Entry: TimelineEntry { let date: Date; let text: String }

struct Provider: TimelineProvider {
    let greeting: String
    func placeholder(in context: Context) -> Entry { Entry(date: .now, text: "placeholder") }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(placeholder(in: context)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let size = "\(Int(context.displaySize.width))x\(Int(context.displaySize.height)) \(context.family)"
        DispatchQueue.global().async {
            completion(Timeline(entries: (0..<3).map { Entry(date: .now.addingTimeInterval(Double($0) * 3600), text: "\(greeting) \($0) \(size)") }, policy: .atEnd))
        }
    }
}

struct SampleView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        VStack(alignment: .leading) {
            Image(systemName: "bird.fill").font(.largeTitle)
            Spacer()
            Text(entry.text).font(.headline)
            Text(String(describing: family)).font(.caption)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundStyle(.white)
        .containerBackground(for: .widget) { LinearGradient(colors: [.purple, .orange], startPoint: .top, endPoint: .bottom) }
    }
}

struct FirstWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "First", provider: Provider(greeting: "Hello")) { SampleView(entry: $0) }
            .configurationDisplayName("First")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ChooseIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose"
    @Parameter(title: "Word", default: "default word") var word: String
}

struct ChooseProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: .now, text: "placeholder") }
    func snapshot(for configuration: ChooseIntent, in context: Context) async -> Entry { placeholder(in: context) }
    func timeline(for configuration: ChooseIntent, in context: Context) async -> Timeline<Entry> {
        Timeline(entries: [Entry(date: .now, text: configuration.word)], policy: .never)
    }
}

struct SecondWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Second", intent: ChooseIntent.self, provider: ChooseProvider()) { entry in
            Text(entry.text).containerBackground(.teal.gradient, for: .widget)
        }
    }
}

@main
struct SampleBundle: WidgetBundle {
    var body: some Widget {
        FirstWidget()
        SecondWidget()
    }
}
