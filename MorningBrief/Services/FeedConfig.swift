import Foundation

/// Everything you might want to tweak about where news comes from, in one place.
nonisolated enum FeedConfig {
    struct Feed: Sendable {
        let name: String
        let url: URL
    }

    /// Checked on 2026-11-24: both return valid feeds (Techmeme is RSS 2.0, The Verge is Atom).
    /// Add more here, e.g. Ars Technica (https://feeds.arstechnica.com/arstechnica/technology-lab)
    /// or TechCrunch (https://techcrunch.com/feed/).
    static let feeds: [Feed] = [
        Feed(name: "Techmeme", url: URL(string: "https://www.techmeme.com/feed.xml")!),
        Feed(name: "The Verge", url: URL(string: "https://www.theverge.com/rss/index.xml")!),
    ]

    /// How many headlines are sent to Claude to choose from.
    static let maxHeadlines = 20

    /// The brief refreshes every day at this hour (24-hour clock, local time).
    static let refreshHour = 7

    /// Claude model used to write the summaries.
    static let model = "claude-haiku-5-5"
}
