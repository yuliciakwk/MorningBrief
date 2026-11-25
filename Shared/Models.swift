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

    var id: String { title }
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

    /// Progress is stored per brief, so sample data and real data never mix.
    var id: String { kind == .sample ? "\(day)-sample" : day }
    var isToday: Bool { day == DayKey.today() }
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
