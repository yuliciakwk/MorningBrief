import SwiftUI
import WidgetKit

// A widget doesn't run all the time. macOS asks the TimelineProvider for a "timeline": a list of
// entries (snapshots of data, each with the time it should appear) plus when to ask again.
// The widget view just draws an entry.

/// One snapshot of what the widget shows.
nonisolated struct BriefEntry: TimelineEntry {
    let date: Date
    let brief: Brief
    let readIDs: Set<String>

    /// Decided by the entry's own time, so the 7 PM entry draws Night Brief by itself.
    var edition: Edition { Edition.at(date) }
    var readCount: Int { brief.stories.filter { readIDs.contains($0.id) }.count }
    var allRead: Bool { !brief.stories.isEmpty && readCount == brief.stories.count }
    var unread: [Story] { brief.unread(readIDs) }

    /// Morning: the Big story. Night: the first unread story (or the Big story if all are read).
    var lead: Story? {
        edition == .night ? (unread.first ?? brief.leadStory) : brief.leadStory
    }

    /// "Big Tech · Tuesday", or "You read everything today" at night once you're done.
    var leadLabel: String {
        if edition == .night && allRead { return "You read everything today" }
        let weekday = (DayKey.date(from: brief.day) ?? date).formatted(.dateTime.weekday(.wide))
        return [lead?.topic.label, weekday].compactMap { $0 }.joined(separator: " · ")
    }

    /// Unread stories other than the lead, for "Next up" / "Then" / "Still unread".
    var otherUnread: [Story] { unread.filter { $0.id != lead?.id } }

    static func sample(_ edition: Edition, readCount: Int = 2) -> BriefEntry {
        let brief = SampleData.brief()
        let hour = edition == .morning ? 9 : 21
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date()) ?? Date()
        return BriefEntry(date: date, brief: brief, readIDs: Set(brief.stories.prefix(readCount).map(\.id)))
    }
}

/// Supplies entries. It reads the brief and progress the app saved in the App Group.
nonisolated struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> BriefEntry {
        BriefEntry(date: Date(), brief: SampleData.brief(), readIDs: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (BriefEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: Date()))
    }

    /// One entry now, plus one at each upcoming 5:00 AM, 7:00 AM and 7:00 PM, so the widget
    /// switches editions on its own. The app also reloads the timeline after each new brief and
    /// each story you read.
    func getTimeline(in context: Context, completion: @escaping (Timeline<BriefEntry>) -> Void) {
        SharedStore.logContainerStatus("Widget")
        let now = Date()
        let dates = [now] + Edition.widgetChangeTimes(after: now)
        completion(Timeline(entries: dates.map(entry(at:)), policy: .atEnd))
    }

    private func entry(at date: Date) -> BriefEntry {
        let brief = SharedStore.briefForDisplay()
        let progress = SharedStore.loadProgress()
        return BriefEntry(date: date, brief: brief, readIDs: progress.readIDs(for: brief.id))
    }
}

@main
struct MorningBriefWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MorningBriefWidget", provider: Provider()) { entry in
            BriefWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    // A dark material, tinted charcoal in the morning and deep violet at night.
                    ZStack {
                        Rectangle().fill(.ultraThickMaterial)
                        entry.edition.backgroundTint
                    }
                    .environment(\.colorScheme, .dark)
                }
                // Tapping anywhere that isn't a story link opens the overview.
                .widgetURL(URL(string: "morningbrief://open"))
        }
        .configurationDisplayName("Morning Brief")
        .description("Today's tech stories, explained in plain words, plus a new word a day.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled() // we add exactly 16pt ourselves (SPEC.md)
    }
}

/// Picks the layout for the widget's size.
struct BriefWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BriefEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall: SmallBriefView(entry: entry)
            case .systemMedium: MediumBriefView(entry: entry)
            case .systemLarge: LargeBriefView(entry: entry)
            // Only for sizes we don't list in supportedFamilies (never shown in the gallery).
            default: MediumBriefView(entry: entry)
            }
        }
        .widgetPadding()
        .environment(\.edition, entry.edition)
        .environment(\.colorScheme, .dark)
    }
}

// Six previews: small, medium and large × Morning and Night, using the sample stories.

#Preview("Small · Morning", as: .systemSmall) { MorningBriefWidget() } timeline: { BriefEntry.sample(.morning) }
#Preview("Small · Night", as: .systemSmall) { MorningBriefWidget() } timeline: { BriefEntry.sample(.night) }
#Preview("Medium · Morning", as: .systemMedium) { MorningBriefWidget() } timeline: { BriefEntry.sample(.morning) }
#Preview("Medium · Night", as: .systemMedium) { MorningBriefWidget() } timeline: { BriefEntry.sample(.night) }
#Preview("Large · Morning", as: .systemLarge) { MorningBriefWidget() } timeline: { BriefEntry.sample(.morning) }
#Preview("Large · Night", as: .systemLarge) { MorningBriefWidget() } timeline: { BriefEntry.sample(.night) }
