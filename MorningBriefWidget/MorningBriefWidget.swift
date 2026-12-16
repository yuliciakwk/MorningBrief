import SwiftUI
import WidgetKit

// A widget doesn't run all the time. macOS asks the TimelineProvider for a "timeline": a list of
// entries (snapshots of data, each with the time it should appear) plus when to ask again.
// The widget view just draws an entry.

/// One snapshot of what the widget shows.
nonisolated struct BriefEntry: TimelineEntry {
    let date: Date
    /// The brief the app saved in the App Group, or nil before it has saved one (first launch).
    let brief: Brief?
    /// Stories already read, from the progress the app saved in the App Group.
    let readIDs: Set<String>

    /// Decided by the entry's own time, so the 7 PM entry draws Night Skim by itself.
    var edition: Edition { Edition.at(date) }
    var stories: [Story] { brief?.stories ?? [] }
    var readCount: Int { stories.filter { readIDs.contains($0.id) }.count }
    var allRead: Bool { !stories.isEmpty && readCount == stories.count }
    /// Unread stories, in the same order as the popover.
    var unread: [Story] { stories.filter { !readIDs.contains($0.id) } }

    /// The first unread story. nil when everything is read (the widget then says you're caught up).
    var lead: Story? { unread.first }

    /// "Big Tech · Tuesday".
    var leadLabel: String {
        let weekday = (brief.flatMap { DayKey.date(from: $0.day) } ?? date).formatted(.dateTime.weekday(.wide))
        return [lead?.topic.label, weekday].compactMap { $0 }.joined(separator: " · ")
    }

    /// The saved brief is from an earlier day and it's already morning (5:00 AM or later), so
    /// today's hasn't arrived yet. Night (until 5:00 AM) still shows yesterday's on purpose.
    /// Sample stories are always "today".
    var isWaitingForToday: Bool {
        guard let brief, brief.kind != .sample, edition == .morning else { return false }
        return brief.day < DayKey.string(for: date)
    }

    /// The unread stories after the lead, for "Next up" / "Then" / "Still unread".
    var otherUnread: [Story] { Array(unread.dropFirst()) }

    static func sample(_ edition: Edition, readCount: Int = 2) -> BriefEntry {
        let brief = SampleData.brief()
        let hour = edition == .morning ? 9 : 21
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date()) ?? Date()
        return BriefEntry(date: date, brief: brief, readIDs: Set(brief.stories.prefix(readCount).map(\.id)))
    }

    /// 6:00 AM with yesterday's real brief still saved (for the preview).
    static func waitingForToday() -> BriefEntry {
        let six = Calendar.current.date(bySettingHour: 6, minute: 0, second: 0, of: Date()) ?? Date()
        var old = SampleData.brief(for: six.addingTimeInterval(-86_400))
        old.kind = .live
        return BriefEntry(date: six, brief: old, readIDs: [])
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

    /// Only reads what the app saved: the brief file and the read progress. No network here.
    private func entry(at date: Date) -> BriefEntry {
        let brief = SharedStore.briefForWidget()
        let readIDs = brief.map { SharedStore.loadProgress().readIDs(for: $0.id) } ?? []
        return BriefEntry(date: date, brief: brief, readIDs: readIDs)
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
        .configurationDisplayName("Skim")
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
            if entry.brief == nil {
                MessageView(entry: entry, title: "Your first Skim is on its way",
                            detail: "Open Skim to load today's stories.")
            } else if entry.isWaitingForToday {
                let time = Edition.arrivalTime(on: entry.date)
                let beforeArrival = Calendar.current.component(.hour, from: entry.date) < Edition.newBriefHour
                MessageView(entry: entry,
                            title: beforeArrival ? "Your Skim arrives at \(time)" : "Today's Skim is on its way",
                            detail: beforeArrival ? "Open Skim to read yesterday's." : "Open Skim to load today's stories.")
            } else if entry.allRead {
                MessageView(entry: entry, title: "You're all caught up",
                            detail: "New Skim at \(Edition.arrivalTime(on: entry.date)).")
            } else {
                switch family {
                case .systemSmall: SmallBriefView(entry: entry)
                case .systemMedium: MediumBriefView(entry: entry)
                case .systemLarge: LargeBriefView(entry: entry)
                // Only for sizes we don't list in supportedFamilies (never shown in the gallery).
                default: MediumBriefView(entry: entry)
                }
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
#Preview("Medium · All read", as: .systemMedium) { MorningBriefWidget() } timeline: { BriefEntry.sample(.morning, readCount: 5) }
#Preview("Medium · 6 AM, yesterday's brief", as: .systemMedium) { MorningBriefWidget() } timeline: { BriefEntry.waitingForToday() }
#Preview("Medium · No brief yet", as: .systemMedium) { MorningBriefWidget() } timeline: { BriefEntry(date: Date(), brief: nil, readIDs: []) }
