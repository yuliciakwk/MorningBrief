import SwiftUI
import WidgetKit

// A widget doesn't run all the time. macOS asks the TimelineProvider for a "timeline": a list of
// entries (snapshots of data) plus when to ask again. The widget view just draws an entry.

/// One snapshot of what the widget shows.
nonisolated struct BriefEntry: TimelineEntry {
    let date: Date
    let brief: Brief
    let progress: ProgressState

    var readCount: Int {
        let read = progress.readIDs(for: brief.id)
        return brief.stories.filter { read.contains($0.id) }.count
    }
}

/// Supplies entries. It reads the brief and progress the app saved in the App Group.
nonisolated struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> BriefEntry {
        BriefEntry(date: Date(), brief: SampleData.brief(), progress: ProgressState())
    }

    func getSnapshot(in context: Context, completion: @escaping (BriefEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BriefEntry>) -> Void) {
        // The app also calls WidgetCenter.reloadAllTimelines() after each new brief and each read
        // story; this policy makes sure we refresh at 7:00 AM even if the app isn't running.
        let next = Calendar.current.nextDate(
            after: Date(),
            matching: DateComponents(hour: 7, minute: 0),
            matchingPolicy: .nextTime
        ) ?? Date().addingTimeInterval(6 * 60 * 60)
        completion(Timeline(entries: [currentEntry()], policy: .after(next)))
    }

    private func currentEntry() -> BriefEntry {
        BriefEntry(date: Date(), brief: SharedStore.briefForDisplay(), progress: SharedStore.loadProgress())
    }
}

@main
struct MorningBriefWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MorningBriefWidget", provider: Provider()) { entry in
            MorningBriefWidgetView(entry: entry)
                .containerBackground(Theme.background, for: .widget)
                // Tapping anywhere on the widget opens the panel via the app's URL scheme.
                .widgetURL(URL(string: "morningbrief://open"))
        }
        .configurationDisplayName("Morning Brief")
        .description("Today's five tech stories and your reading streak.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Picks the layout for the widget's size.
struct MorningBriefWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BriefEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall: SmallBriefView(entry: entry)
            default: MediumBriefView(entry: entry)
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

#Preview(as: .systemMedium) {
    MorningBriefWidget()
} timeline: {
    BriefEntry(date: .now, brief: SampleData.brief(), progress: ProgressState())
}

#Preview(as: .systemSmall) {
    MorningBriefWidget()
} timeline: {
    BriefEntry(date: .now, brief: SampleData.brief(), progress: ProgressState())
}
