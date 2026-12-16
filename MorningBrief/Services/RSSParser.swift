import Foundation

/// One headline from a feed, before Claude summarises it.
nonisolated struct FeedItem: Sendable, Hashable {
    var title: String
    var link: String
    var summary: String
    var source: String
    var published: Date?
    /// The feed's category, if it has one (Politics: the region, e.g. "Canada").
    var category: String? = nil
}

/// Parses RSS 2.0 (`<item>`) and Atom (`<entry>`) feeds with Apple's `XMLParser`.
///
/// XMLParser is event-based: it calls our delegate methods as it reads each opening tag, chunk
/// of text and closing tag, and we collect the pieces we care about.
nonisolated final class RSSParser: NSObject, XMLParserDelegate {
    private let source: String
    private var items: [FeedItem] = []
    private var current: [String: String]?
    private var currentAtomLink: String?
    private var text = ""

    private init(source: String) {
        self.source = source
    }

    /// Returns the feed's items, newest first.
    static func parse(_ data: Data, source: String) -> [FeedItem] {
        let delegate = RSSParser(source: source)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.items.sorted { ($0.published ?? .distantPast) > ($1.published ?? .distantPast) }
    }

    // MARK: - XMLParserDelegate

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        text = ""
        if name == "item" || name == "entry" {
            current = [:]
            currentAtomLink = nil
        } else if name == "link", current != nil, let href = attributes["href"] {
            // Atom puts the URL in an attribute: <link rel="alternate" href="..."/>
            if attributes["rel"] == nil || attributes["rel"] == "alternate" {
                currentAtomLink = currentAtomLink ?? href
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(decoding: CDATABlock, as: UTF8.self)
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        guard current != nil else { return }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)

        switch name {
        case "item", "entry":
            finishItem()
        case "title", "link", "description", "summary", "content", "pubDate", "published", "updated":
            // Keep the first value we see for each field.
            if !value.isEmpty, current?[name] == nil { current?[name] = value }
        default:
            break
        }
        text = ""
    }

    private func finishItem() {
        guard let fields = current else { return }
        current = nil

        let title = Self.plainText(fields["title"] ?? "")
        let link = currentAtomLink ?? fields["link"] ?? ""
        guard !title.isEmpty, link.hasPrefix("http") else { return }

        let rawSummary = fields["description"] ?? fields["summary"] ?? fields["content"] ?? ""
        let dateString = fields["pubDate"] ?? fields["published"] ?? fields["updated"]

        items.append(FeedItem(
            title: title,
            link: link,
            summary: String(Self.plainText(rawSummary).prefix(400)),
            source: source,
            published: dateString.flatMap(Self.parseDate)
        ))
    }

    // MARK: - Helpers

    /// Removes HTML tags and decodes the most common entities.
    static func plainText(_ html: String) -> String {
        var s = html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        let entities = ["&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'",
                        "&apos;": "'", "&nbsp;": " ", "&#8217;": "’", "&#8216;": "‘",
                        "&#8220;": "“", "&#8221;": "”", "&#8212;": "—", "&#8211;": "–"]
        for (entity, char) in entities { s = s.replacingOccurrences(of: entity, with: char) }
        return s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Handles RSS dates ("Tue, 24 Nov 2026 14:05:00 -0500") and Atom dates (ISO 8601).
    static func parseDate(_ string: String) -> Date? {
        if let date = try? Date(string, strategy: .iso8601) { return date }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for format in ["EEE, dd MMM yyyy HH:mm:ss Z", "EEE, dd MMM yyyy HH:mm:ss zzz", "EEE, d MMM yyyy HH:mm Z"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: string) { return date }
        }
        return nil
    }
}
