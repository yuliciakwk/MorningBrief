import Foundation
import WidgetKit

/// The whole pipeline: fetch feeds → ask Claude for 5 stories → cache → tell the widget.
nonisolated enum BriefService {
    enum ServiceError: LocalizedError {
        case noHeadlines
        var errorDescription: String? { "Couldn't load any headlines. Check your connection." }
    }

    /// Builds today's brief. Throws only when there's nothing at all to show (e.g. offline);
    /// if Claude fails, it falls back to plain headlines instead.
    static func makeBrief(apiKey: String?, now: Date = Date()) async throws -> Brief {
        let items = await fetchHeadlines()
        guard !items.isEmpty else { throw ServiceError.noHeadlines }

        var kind = Brief.Kind.headlines
        var stories = fallbackStories(from: items)
        var term: Term?

        if let apiKey {
            do {
                (stories, term) = try await AnthropicClient(apiKey: apiKey).writeBrief(from: items)
                kind = .live
            } catch {
                print("Claude summary failed, using plain headlines: \(error.localizedDescription)")
            }
        }

        let brief = Brief(day: DayKey.string(for: now), generatedAt: now, kind: kind, stories: stories, term: term)
        SharedStore.saveBrief(brief)
        WidgetCenter.shared.reloadAllTimelines()
        return brief
    }

    /// Downloads all feeds at the same time and mixes them, newest first.
    static func fetchHeadlines() async -> [FeedItem] {
        // A task group runs several async jobs in parallel and collects their results.
        let perFeed = await withTaskGroup(of: [FeedItem].self) { group in
            for feed in FeedConfig.feeds {
                group.addTask {
                    var request = URLRequest(url: feed.url, timeoutInterval: 20)
                    request.setValue("MorningBrief/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
                    guard let (data, _) = try? await URLSession.shared.data(for: request) else { return [] }
                    return RSSParser.parse(data, source: feed.name)
                }
            }
            var all: [[FeedItem]] = []
            for await items in group { all.append(items) }
            return all
        }

        // Interleave feeds (1st of each, then 2nd of each...) so one feed can't crowd out the other.
        var mixed: [FeedItem] = []
        var seen = Set<String>()
        for position in 0..<(perFeed.map(\.count).max() ?? 0) {
            for items in perFeed where position < items.count {
                let item = items[position]
                if seen.insert(item.link).inserted { mixed.append(item) }
            }
        }
        return Array(mixed.prefix(FeedConfig.maxHeadlines))
    }

    /// Plain headlines, used when the API key is missing or Claude's reply isn't valid.
    static func fallbackStories(from items: [FeedItem]) -> [Story] {
        items.prefix(5).enumerated().map { index, item in
            let (outlet, body) = splitTechmemeByline(item.summary)
            let text = firstSentences(of: body, count: 2)
            return Story(
                topic: guessTopic(item.title + " " + item.summary),
                title: item.title,
                summary: text.isEmpty ? item.title : text,
                simple: text.isEmpty ? item.title : text,
                source: outlet ?? item.source,
                url: item.link,
                date: item.published?.formatted(.dateTime.month(.abbreviated).day()) ?? "",
                isBig: index == 0
            )
        }
    }

    /// Techmeme descriptions start with "Author / Outlet : ". Returns ("Outlet", rest of text).
    private static func splitTechmemeByline(_ text: String) -> (String?, String) {
        guard let range = text.range(of: " : "), text.distance(from: text.startIndex, to: range.lowerBound) < 80 else {
            return (nil, text)
        }
        let byline = text[..<range.lowerBound]
        let outlet = byline.split(separator: "/").last.map { $0.trimmingCharacters(in: .whitespaces) }
        return (outlet, String(text[range.upperBound...]))
    }

    private static func firstSentences(of text: String, count: Int) -> String {
        var sentences: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { sentence, _, _, stop in
            if let sentence { sentences.append(sentence.trimmingCharacters(in: .whitespaces)) }
            if sentences.count == count { stop = true }
        }
        return sentences.joined(separator: " ")
    }

    private static func guessTopic(_ text: String) -> Topic {
        let lower = text.lowercased()
        let rules: [(Topic, [String])] = [
            (.security, ["hack", "breach", "malware", "ransomware", "vulnerab", "exploit", "security", "cyber"]),
            (.apple, ["apple", "iphone", "ipad", "ios ", "macos", "mac ", "siri", "vision pro"]),
            (.robotics, ["robot", "humanoid", "drone", "self-driving", "autonomous", "waymo"]),
            (.ai, [" ai ", "ai-", "openai", "anthropic", "claude", "gpt", "gemini", "llm", "chatbot", "model"]),
        ]
        let padded = " \(lower) "
        return rules.first { _, words in words.contains { padded.contains($0) } }?.0 ?? .bigTech
    }
}
