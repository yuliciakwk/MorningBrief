import CryptoKit
import Foundation
import os
import WidgetKit

/// The whole pipeline: fetch feeds → ask Claude for 5 stories → cache → tell the widget.
nonisolated enum BriefService {
    enum ServiceError: LocalizedError {
        case noHeadlines
        var errorDescription: String? { "Couldn't load any headlines. Check your connection." }
    }

    private static let log = Logger(subsystem: "com.yulikwok.morningbrief", category: "Summaries")

    enum Outcome {
        /// `summaryError` is a plain-language reason when Claude failed and the brief is headlines only.
        case updated(Brief, summaryError: String? = nil)
        /// The headlines are the same as in today's cached brief, so nothing was regenerated.
        case upToDate
    }

    /// Builds today's brief. Downloads the feeds first (free) and only calls Claude (paid) when
    /// the headlines differ from today's cached brief.
    /// Throws only when there's nothing at all to show (e.g. offline);
    /// if Claude fails, it falls back to plain headlines (unless today already has a Claude brief).
    static func makeBrief(apiKey: String?, now: Date = Date()) async throws -> Outcome {
        let items = await fetchHeadlines()
        guard !items.isEmpty else { throw ServiceError.noHeadlines }

        let hash = fingerprint(of: items)
        if let cached = SharedStore.loadBrief(),
           cached.day == DayKey.string(for: now),
           cached.headlinesHash == hash,
           cached.kind == .live || apiKey == nil { // a headlines-only brief still deserves a Claude retry
            return .upToDate
        }

        var kind = Brief.Kind.headlines
        var stories = fallbackStories(from: items)
        var term: Term?
        var summaryError: String?

        if let apiKey {
            do {
                (stories, term) = try await summarise(items, apiKey: apiKey, now: now)
                kind = .live
            } catch {
                summaryError = AnthropicClient.plainReason(for: error)
                log.error("Claude summary failed, using plain headlines: \(summaryError ?? "", privacy: .public)")
            }
        }

        // Claude failed, but today's Claude-written brief is already saved: keep it rather than
        // replace it with raw feed headlines (this is how the widget once ended up with them).
        if kind == .headlines, let cached = SharedStore.loadBrief(),
           cached.day == DayKey.string(for: now), cached.kind == .live {
            return .updated(cached)
        }

        let brief = Brief(day: DayKey.string(for: now), generatedAt: now, kind: kind, stories: stories,
                          term: term, headlinesHash: hash)
        SharedStore.saveBrief(brief)
        WidgetCenter.shared.reloadAllTimelines()
        return .updated(brief, summaryError: summaryError)
    }

    /// Asks Claude for the brief, retrying once after 3 seconds if the failure looks temporary
    /// (a timeout, a dropped connection, overload). Each attempt counts as one API call.
    private static func summarise(_ items: [FeedItem], apiKey: String, now: Date) async throws -> (stories: [Story], term: Term?) {
        let client = AnthropicClient(apiKey: apiKey)
        do {
            SharedStore.recordAPICall(now: now)
            return try await client.writeBrief(from: items)
        } catch where AnthropicClient.isTemporary(error) {
            log.notice("Claude summary failed (\(AnthropicClient.plainReason(for: error), privacy: .public)), retrying once")
            try await Task.sleep(for: .seconds(3))
            SharedStore.recordAPICall(now: now)
            return try await client.writeBrief(from: items)
        }
    }

    /// SHA-256 of the headlines' links and titles. Sorted, because feeds finish downloading
    /// in a random order and that shouldn't count as a change.
    static func fingerprint(of items: [FeedItem]) -> String {
        let text = items.map { "\($0.link)\t\($0.title)" }.sorted().joined(separator: "\n")
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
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
