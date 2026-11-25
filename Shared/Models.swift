import Foundation

// Plain data types. `nonisolated` means they aren't tied to the main actor, so the widget and
// background tasks can create and decode them too.

nonisolated enum Topic: String, Codable, CaseIterable, Sendable {
    case ai = "AI"
    case robotics = "Robotics"
    case apple = "Apple"
    case security = "Security"
    case bigTech = "Big Tech"

    var label: String { rawValue }

    /// Unknown topics (for example from an older cache) fall back to Big Tech instead of failing.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Topic(rawValue: raw) ?? .bigTech
    }
}

/// One story in the brief. The field names match the JSON the Anthropic API returns.
nonisolated struct Story: Codable, Identifiable, Hashable, Sendable {
    var topic: Topic
    var title: String
    /// 2–3 sentences, key facts wrapped in **markdown bold**.
    var summary: String
    /// The same story in plain English with an everyday comparison.
    var simple: String
    var source: String
    var url: String
    /// Display date such as "Nov 18".
    var date: String
    var isBig: Bool
    /// The key fact: an exact piece of `summary` (without the ** marks), max ~45 characters.
    var highlight: String? = nil
    /// 1–2 plain sentences for the widget (max ~140 characters) that contain `highlight`.
    var widgetSummary: String? = nil
    /// ONE sentence (max 80 characters) containing `highlight`, for the medium widget.
    var widgetShort: String? = nil

    var id: String { title }

    /// The summary without markdown ** marks (the app shows key facts with the highlighter now).
    var plainSummary: String { summary.replacingOccurrences(of: "**", with: "") }
    var plainSimple: String { simple.replacingOccurrences(of: "**", with: "") }

    /// Short text for the widget: `widgetSummary`, or the first sentence of the summary.
    var widgetText: String {
        if let widgetSummary, !widgetSummary.isEmpty { return widgetSummary }
        return Self.sentences(plainSummary).first ?? plainSummary
    }

    /// Text for the medium widget: `widgetShort`, or the sentence holding the highlight.
    var shortText: String {
        if let widgetShort, !widgetShort.isEmpty { return widgetShort }
        return oneSentence
    }

    /// One sentence from `widgetText`: the one holding the highlight if possible.
    var oneSentence: String {
        let sentences = Self.sentences(widgetText)
        if let highlight, let match = sentences.first(where: { $0.contains(highlight) }) { return match }
        return sentences.first ?? widgetText
    }

    /// `morningbrief://story/{id}` deep link that opens this story in the panel.
    var deepLink: URL {
        let encoded = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return URL(string: "morningbrief://story/\(encoded)") ?? URL(string: "morningbrief://open")!
    }

    static func sentences(_ text: String) -> [String] {
        var result: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { sentence, _, _, _ in
            if let sentence { result.append(sentence.trimmingCharacters(in: .whitespacesAndNewlines)) }
        }
        return result.filter { !$0.isEmpty }
    }
}

/// One technical term per brief, explained in plain English.
nonisolated struct Term: Codable, Hashable, Sendable {
    var word: String
    /// Plain English, max ~70 characters.
    var definition: String
    /// Which story it comes from (that story's url).
    var storyId: String
    /// One plain-English sentence using the term. Optional: older caches have none.
    var example: String? = nil

    /// `morningbrief://word` opens the Word card in the panel.
    static let deepLink = URL(string: "morningbrief://word")!
}

/// A day's brief: five stories plus where they came from.
nonisolated struct Brief: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case live        // summarised by Claude
        case headlines   // the API failed, so plain RSS headlines
        case sample      // built-in sample data
    }

    /// The day this brief is for, as "yyyy-MM-dd".
    var day: String
    var generatedAt: Date
    var kind: Kind
    var stories: [Story]
    /// "New word" / "This morning's word". Optional: older caches and headline briefs have none.
    var term: Term? = nil
    /// Fingerprint of the RSS headlines this brief was written from, so "Refresh now" can skip
    /// the Claude API when nothing changed. Optional: older caches have none.
    var headlinesHash: String? = nil

    /// Progress is stored per brief, so sample data and real data never mix.
    var id: String { kind == .sample ? "\(day)-sample" : day }
    var isToday: Bool { day == DayKey.today() }
    /// The day's most important story (the "Big story"), or the first one.
    var leadStory: Story? { stories.first(where: \.isBig) ?? stories.first }

    /// The story the term comes from.
    var termStory: Story? {
        guard let term else { return nil }
        return stories.first { $0.url == term.storyId || $0.id == term.storyId }
    }

    func story(withID id: String) -> Story? { stories.first { $0.id == id } }

    /// Unread stories in brief order.
    func unread(_ readIDs: Set<String>) -> [Story] { stories.filter { !readIDs.contains($0.id) } }

    /// "Today" or "Yesterday" (relative to when this brief was made), otherwise the short
    /// date such as "Nov 18". Falls back to the story's own text if the date can't be read.
    func dateLabel(for story: Story, calendar: Calendar = .current) -> String {
        guard let date = Self.storyDate(story.date, near: generatedAt, calendar: calendar) else { return story.date }
        let made = calendar.startOfDay(for: generatedAt)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: made).day ?? 99
        switch days {
        case 0: return "Today"
        case 1: return "Yesterday"
        default: return story.date
        }
    }

    /// Reads "Nov 18" (which has no year) as the most recent Nov 18 on or before `reference`.
    static func storyDate(_ text: String, near reference: Date, calendar: Calendar = .current) -> Date? {
        for locale in [Locale(identifier: "en_US_POSIX"), Locale.current] {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "MMM d"
            guard let parsed = formatter.date(from: text.trimmingCharacters(in: .whitespaces)) else { continue }
            let parts = calendar.dateComponents([.month, .day], from: parsed)
            let year = calendar.component(.year, from: reference)
            guard var date = calendar.date(from: DateComponents(year: year, month: parts.month, day: parts.day)) else { continue }
            // "Dec 31" read on Jan 1 belongs to last year.
            if date > reference.addingTimeInterval(24 * 60 * 60),
               let lastYear = calendar.date(byAdding: .year, value: -1, to: date) { date = lastYear }
            return date
        }
        return nil
    }

    /// Short "Nov 18"-style date, in the same format the stories use.
    static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }

    /// A rough reading time: about 35 seconds per story.
    var readingMinutes: Int { max(1, Int((Double(stories.count) * 35 / 60).rounded())) }
}

/// Converts dates to and from "yyyy-MM-dd" in the user's time zone.
nonisolated enum DayKey {
    static func string(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func today() -> String { string(for: Date()) }

    static func date(from key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
