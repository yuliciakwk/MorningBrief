import Foundation

// The four topics Skim can cover. Each has its own feeds, AI instructions, word domain and
// accent colour (the colour lives in Theme.swift because it needs SwiftUI). See SPEC.md "Topics".

/// One RSS or Atom feed. `category` labels every story from it (Politics uses it for the region).
nonisolated struct NewsFeed: Sendable, Hashable {
    let name: String
    let url: URL
    var category: String? = nil

    init(_ name: String, _ url: String, category: String? = nil) {
        self.name = name
        self.url = URL(string: url)!
        self.category = category
    }
}

/// Politics regions, switched on and off in Settings.
nonisolated enum PoliticsRegion: String, Codable, CaseIterable, Identifiable, Sendable {
    case canada, us, world

    var id: String { rawValue }
    var label: String {
        switch self {
        case .canada: "Canada"
        case .us: "US"
        case .world: "World"
        }
    }

    static let defaultOn: Set<PoliticsRegion> = [.canada, .world]

    /// A balanced mix of reputable outlets from across the political spectrum, at least 4 each.
    /// All checked on 2026-12-16 (they returned current items).
    var feeds: [NewsFeed] {
        switch self {
        case .canada: [
            NewsFeed("CBC Politics", "https://www.cbc.ca/webfeed/rss/rss-politics", category: label),
            NewsFeed("Toronto Star", "https://www.thestar.com/search/?f=rss&t=article&c=politics*&l=50&s=start_time&sd=desc", category: label),
            NewsFeed("Global News", "https://globalnews.ca/politics/feed/", category: label),
            NewsFeed("The Globe and Mail", "https://www.theglobeandmail.com/arc/outboundfeeds/rss/category/politics/", category: label),
            NewsFeed("Toronto Sun", "https://torontosun.com/category/news/politics/feed", category: label),
        ]
        case .us: [
            NewsFeed("NPR", "https://feeds.npr.org/1014/rss.xml", category: label),
            NewsFeed("Politico", "https://rss.politico.com/politics-news.xml", category: label),
            NewsFeed("The Hill", "https://thehill.com/homenews/feed/", category: label),
            NewsFeed("PBS NewsHour", "https://www.pbs.org/newshour/feeds/rss/politics", category: label),
            NewsFeed("The Wall Street Journal", "https://feeds.content.dowjones.io/public/rss/socialpoliticsfeed", category: label),
            NewsFeed("Fox News", "https://moxie.foxnews.com/google-publisher/politics.xml", category: label),
            NewsFeed("Washington Examiner", "https://www.washingtonexaminer.com/feed", category: label),
        ]
        case .world: [
            NewsFeed("BBC News", "https://feeds.bbci.co.uk/news/world/rss.xml", category: label),
            NewsFeed("The Guardian", "https://www.theguardian.com/world/rss", category: label),
            NewsFeed("The Wall Street Journal", "https://feeds.content.dowjones.io/public/rss/RSSWorldNews", category: label),
            NewsFeed("Al Jazeera", "https://www.aljazeera.com/xml/rss/all.xml", category: label),
            NewsFeed("DW", "https://rss.dw.com/rdf/rss-en-world", category: label),
            NewsFeed("France 24", "https://www.france24.com/en/rss", category: label),
        ]
        }
    }
}

nonisolated enum SkimTopic: String, Codable, CaseIterable, Identifiable, Sendable {
    case tech, finance, stocks, politics

    var id: String { rawValue }

    var name: String {
        switch self {
        case .tech: "Tech"
        case .finance: "Finance"
        case .stocks: "Stocks"
        case .politics: "Politics"
        }
    }

    /// The morning accent (night is lavender for every topic).
    var accentHex: UInt32 {
        switch self {
        case .tech: 0xFFD43B     // yellow
        case .finance: 0x69DB7C  // green
        case .stocks: 0x3BC9DB   // teal
        case .politics: 0xFFA94D // orange: deliberately not party red or blue
        }
    }

    static let defaultEnabled: [SkimTopic] = [.tech]

    // MARK: - Feeds

    /// Where the headlines come from. Politics depends on the regions switched on in Settings.
    func feeds(regions: Set<PoliticsRegion>) -> [NewsFeed] {
        switch self {
        case .tech: [
            NewsFeed("Techmeme", "https://www.techmeme.com/feed.xml"),
            NewsFeed("The Verge", "https://www.theverge.com/rss/index.xml"),
        ]
        case .finance: [
            NewsFeed("CNBC", "https://www.cnbc.com/id/20910258/device/rss/rss.html"),
            NewsFeed("BBC News", "https://feeds.bbci.co.uk/news/business/rss.xml"),
            NewsFeed("CBC News", "https://www.cbc.ca/webfeed/rss/rss-business"),
            NewsFeed("The Wall Street Journal", "https://feeds.content.dowjones.io/public/rss/socialeconomyfeed"),
            NewsFeed("The Guardian", "https://www.theguardian.com/business/rss"),
            NewsFeed("NPR", "https://feeds.npr.org/1017/rss.xml"),
        ]
        case .stocks: [ // market news only: no price feeds
            NewsFeed("The Wall Street Journal", "https://feeds.content.dowjones.io/public/rss/RSSMarketsMain"),
            NewsFeed("CNBC", "https://www.cnbc.com/id/20409666/device/rss/rss.html"),
            NewsFeed("MarketWatch", "https://feeds.content.dowjones.io/public/rss/mw_topstories"),
            NewsFeed("Investing.com", "https://www.investing.com/rss/news_25.rss"),
            NewsFeed("The Globe and Mail", "https://www.theglobeandmail.com/arc/outboundfeeds/rss/category/investing/markets/"),
        ]
        case .politics:
            PoliticsRegion.allCases.filter(regions.contains).flatMap(\.feeds)
        }
    }

    /// How many headlines are sent to Claude to choose from.
    var maxHeadlines: Int { self == .politics ? 30 : 20 }

    // MARK: - Story categories (the grey label above each headline)

    /// The categories Claude may use. Politics uses the region of the story's feed.
    var categories: [String] {
        switch self {
        case .tech: ["AI", "Robotics", "Apple", "Security", "Big Tech"]
        case .finance: ["Economy", "Banking", "Business", "Jobs", "Housing", "Trade"]
        case .stocks: ["Markets", "Earnings", "Deals", "Central banks", "Companies"]
        case .politics: PoliticsRegion.allCases.map(\.label)
        }
    }

    /// Used for plain-headline fallbacks and unknown values.
    var fallbackCategory: String {
        switch self {
        case .tech: "Big Tech"
        case .finance: "Economy"
        case .stocks: "Markets"
        case .politics: "World"
        }
    }

    // MARK: - AI prompt focus

    /// Who the brief is for and what it covers (the start of the system prompt).
    var promptFocus: String {
        switch self {
        case .tech:
            "You write a short morning tech news brief for a busy computer science student."
        case .finance:
            "You write a short morning business and economy news brief for a busy university student who is new to finance."
        case .stocks:
            "You write a short morning stock market news brief for a busy university student who is new to investing. You explain the news only."
        case .politics:
            "You write a short, strictly neutral morning politics news brief for a busy university student."
        }
    }

    /// Extra rules for this topic, added to the user prompt.
    var promptRules: [String] {
        switch self {
        case .tech, .finance:
            []
        case .stocks: [
            "Never give investment advice: no buy, sell or hold suggestions, no price targets, no predictions of where a stock or the market will go, and never tell the reader what to do with their money.",
            "Don't add prices, percentages or index levels that aren't in the items.",
            "Skip items that are mainly stock picks or investing tips (for example \"stocks to buy now\").",
        ]
        case .politics: [
            "Summarise neutrally in plain, factual language, and attribute claims to whoever made them (\"the government says…\").",
            "When a story is contested, say what each side says, fairly and in comparable detail.",
            "Never give opinions, judgements, predictions or recommendations, and avoid loaded or emotional words.",
            "Use **bold** and the highlight only for facts (what happened, numbers, votes, dates), never for one side's claims.",
            "Skip opinion, editorial, column and commentary pieces; choose only news reports.",
            "Each item has a Region. Use it as the story's topic, and include stories from every region listed if there are enough.",
            "In \"simple\", any everyday comparison must explain how the process works, never take a side.",
        ]
        }
    }

    /// "outside tech", used in the plain-English instruction.
    var outsiderPhrase: String {
        switch self {
        case .tech: "someone outside tech"
        case .finance, .stocks: "someone with no finance background"
        case .politics: "someone who doesn't follow politics"
        }
    }

    /// What kind of word of the day to pick.
    var termDomain: String {
        switch self {
        case .tech:
            "a technical word or phrase that a first-year computer science student might not know (e.g. \"supply chain attack\")"
        case .finance:
            "a finance or economics term that a student new to finance might not know (e.g. \"yield curve\")"
        case .stocks:
            "a stock market term that a new investor might not know (e.g. \"short interest\")"
        case .politics:
            "a civics term, such as a part of how government, elections or law-making work (e.g. \"minority government\", \"filibuster\")"
        }
    }

    // MARK: - Storage

    /// Tech keeps the original file names so existing data carries over.
    var briefFile: String { self == .tech ? "brief.json" : "brief-\(rawValue).json" }
    var previousBriefFile: String { self == .tech ? "brief-previous.json" : "brief-\(rawValue)-previous.json" }
}
