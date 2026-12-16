import Foundation

/// Calls the Anthropic Messages API to turn one topic's headlines into 5 short stories.
///
/// There's no official Anthropic SDK for Swift, so this sends a plain HTTPS request.
/// Docs: https://platform.claude.com/docs/en/api/messages
nonisolated struct AnthropicClient: Sendable {
    let apiKey: String
    var model = FeedConfig.model

    enum ClientError: LocalizedError {
        case http(Int, String)
        case noText
        case stopped(String)
        case invalid(String)

        var errorDescription: String? {
            switch self {
            case .http(401, _): "The API key was rejected. Check it in Settings."
            case .http(let code, let message): "API error \(code): \(message)"
            case .noText: "The API returned no text."
            case .stopped(let reason): "The API stopped early (\(reason))."
            case .invalid(let why): "The API returned an unexpected brief: \(why)"
            }
        }
    }

    /// A short, plain-language reason for a failed summary, for the panel and the log.
    /// Built only from the error type, the HTTP status and the API's own message, so it can
    /// never contain the API key (the key lives only in the request header, which we never log).
    static func plainReason(for error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .timedOut: return "the request timed out (the Mac may have gone to sleep)"
            case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                return "no connection to Claude"
            default: return urlError.localizedDescription
            }
        }
        if case .http(let code, let message) = error as? ClientError {
            switch code {
            case 401: return "the API key was rejected. Check it in Settings"
            case 429: return "too many requests. Try again in a minute"
            case 529, 500...599: return "Claude is overloaded right now (\(code))"
            case 400 where message.localizedCaseInsensitiveContains("credit"): return "your API credit has run out"
            default: return "API error \(code): \(message)"
            }
        }
        return error.localizedDescription
    }

    /// Worth one automatic retry: timeouts, dropped connections, overload and rate limits.
    static func isTemporary(_ error: Error) -> Bool {
        if let urlError = error as? URLError {
            return [.timedOut, .networkConnectionLost, .notConnectedToInternet, .cannotConnectToHost].contains(urlError.code)
        }
        if case .http(let code, _) = error as? ClientError { return code == 429 || code >= 500 }
        return false
    }

    /// Returns the topic's 5 stories and (if valid) its word of the day. One API call.
    func writeBrief(from items: [FeedItem], topic: SkimTopic) async throws -> (stories: [Story], term: Term?) {
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody(items, topic: topic))

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error.message ?? "No details"
            throw ClientError.http(status, message)
        }

        let reply = try JSONDecoder().decode(MessageResponse.self, from: data)
        if let reason = reply.stopReason, reason == "refusal" || reason == "max_tokens" {
            throw ClientError.stopped(reason)
        }
        // The reply can contain several blocks (e.g. "thinking"); the JSON is in the text block.
        guard let text = reply.content.first(where: { $0.type == "text" })?.text else {
            throw ClientError.noText
        }
        let payload = try JSONDecoder().decode(BriefPayload.self, from: Data(text.utf8))
        let stories = try Self.validated(payload.stories, allowedLinks: Set(items.map(\.link)))
            .map { Self.knownCategory($0, topic: topic) }
        return (stories, Self.validatedTerm(payload.term, stories: stories))
    }

    // MARK: - Request

    private func requestBody(_ items: [FeedItem], topic: SkimTopic) -> [String: Any] {
        [
            "model": model,
            "max_tokens": 16000,
            "system": Self.systemPrompt(topic),
            "messages": [["role": "user", "content": Self.userPrompt(items, topic: topic)]],
            "output_config": [
                // Summarising headlines is simple, so low effort keeps it fast and cheap.
                "effort": "low",
                // Structured output: the API guarantees the reply matches this JSON schema.
                "format": ["type": "json_schema", "schema": Self.schema(topic)],
            ],
        ]
    }

    static func systemPrompt(_ topic: SkimTopic) -> String {
        """
        \(topic.promptFocus) \
        You only use facts that appear in the headlines and descriptions you are given; never add \
        numbers, names or claims that aren't there.
        """
    }

    static func userPrompt(_ items: [FeedItem], topic: SkimTopic) -> String {
        let list = items.enumerated().map { index, item in
            let date = item.published?.formatted(.dateTime.month(.abbreviated).day()) ?? "unknown"
            let region = item.category.map { " · Region: \($0)" } ?? ""
            return """
            [\(index + 1)] \(item.title)
            Feed: \(item.source) · Date: \(date)\(region)
            Link: \(item.link)
            Description: \(item.summary.isEmpty ? "(none)" : item.summary)
            """
        }.joined(separator: "\n\n")

        let categories = topic.categories.map { "\"\($0)\"" }.joined(separator: ", ")
        let rules = topic.promptRules.isEmpty ? "" : """

        Rules for this brief:
        \(topic.promptRules.map { "- \($0)" }.joined(separator: "\n"))

        """

        return """
        Here are today's \(topic.name.lowercased()) headlines:

        \(list)
        \(rules)
        Pick the 5 most important and distinct stories (no two about the same event). For each one:
        - topic: the best fit of \(categories).
        - title: a short, plain headline (at most 60 characters, sentence case, no clickbait).
        - summary: 2–3 sentences. Wrap the 2–3 key facts (numbers, names, what changed) in **double asterisks**.
        - simple: the same story in plain English for \(topic.outsiderPhrase), 2–3 sentences, with one \
        everyday comparison. You may bold 1–2 key phrases with **double asterisks**.
        - source: the original publication. Techmeme descriptions start with "Author / Outlet :", \
        so use that Outlet (e.g. "Julia Boorstin / CNBC :" → "CNBC"); otherwise use the Feed name.
        - url: the item's Link, copied exactly.
        - date: the item's Date, like "Nov 18".
        - isBig: true for exactly one story, the most consequential of the day; false for the rest.
        - highlight: the single key fact, copied character for character from your summary but \
        without the ** marks, at most 45 characters (e.g. "from 40% to 95%").
        - widgetSummary: 1–2 plain-English sentences, at most 140 characters, no ** marks, that \
        contain the highlight text exactly as written.
        - widgetShort: ONE plain-English sentence, at most 80 characters, no ** marks, that \
        contains the full highlight text exactly as written.
        Order the stories from most to least important.

        Also pick one term from one of these 5 stories: \(topic.termDomain).
        - term.word: the term.
        - term.definition: what it means in plain English, at most 70 characters.
        - term.storyId: the url of the story it comes from, copied exactly.
        - term.example: one plain-English sentence that shows what the term means, ideally with \
        an everyday comparison (at most 120 characters).
        """
    }

    /// JSON schema for the reply:
    /// `{ "stories": [ { topic, title, summary, simple, source, url, date, isBig, highlight, widgetSummary, widgetShort } ],
    ///    "term": { word, definition, storyId, example } }`.
    static func schema(_ topic: SkimTopic) -> [String: Any] { [
        "type": "object",
        "properties": [
            "stories": [
                "type": "array",
                "items": [
                    "type": "object",
                    "properties": [
                        "topic": ["type": "string", "enum": topic.categories],
                        "title": ["type": "string"],
                        "summary": ["type": "string"],
                        "simple": ["type": "string"],
                        "source": ["type": "string"],
                        "url": ["type": "string"],
                        "date": ["type": "string"],
                        "isBig": ["type": "boolean"],
                        "highlight": ["type": "string"],
                        "widgetSummary": ["type": "string"],
                        "widgetShort": ["type": "string"],
                    ],
                    "required": ["topic", "title", "summary", "simple", "source", "url", "date", "isBig",
                                 "highlight", "widgetSummary", "widgetShort"],
                    "additionalProperties": false,
                ],
            ],
            "term": [
                "type": "object",
                "properties": [
                    "word": ["type": "string"],
                    "definition": ["type": "string"],
                    "storyId": ["type": "string"],
                    "example": ["type": "string"],
                ],
                "required": ["word", "definition", "storyId", "example"],
                "additionalProperties": false,
            ],
        ],
        "required": ["stories", "term"],
        "additionalProperties": false,
    ] }

    // MARK: - Validation

    /// Checks the reply really is a usable brief. Throws if not, so the caller can fall back.
    static func validated(_ stories: [Story], allowedLinks: Set<String>) throws -> [Story] {
        guard stories.count == 5 else { throw ClientError.invalid("expected 5 stories, got \(stories.count)") }
        for story in stories {
            let fields = [story.title, story.summary, story.simple, story.source, story.date]
            guard fields.allSatisfy({ !$0.trimmingCharacters(in: .whitespaces).isEmpty }) else {
                throw ClientError.invalid("a story has an empty field")
            }
            // Only open links that came from the feeds, never one the model made up.
            guard allowedLinks.contains(story.url) else {
                throw ClientError.invalid("unknown link \(story.url)")
            }
        }
        guard Set(stories.map(\.title)).count == 5 else { throw ClientError.invalid("duplicate titles") }
        guard stories.filter(\.isBig).count == 1 else {
            throw ClientError.invalid("expected exactly one big story")
        }
        return stories.map(cleanedHighlight)
    }

    /// A category outside the topic's list (it shouldn't happen with the schema) becomes the default.
    static func knownCategory(_ story: Story, topic: SkimTopic) -> Story {
        var story = story
        if !topic.categories.contains(story.category) { story.category = topic.fallbackCategory }
        return story
    }

    /// Keeps `highlight` only if it really appears in the summary; drops an empty widget summary.
    /// (A bad highlight just means no marker, not a failed brief.)
    static func cleanedHighlight(_ story: Story) -> Story {
        var story = story
        let highlight = story.highlight?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        story.highlight = !highlight.isEmpty && story.plainSummary.contains(highlight) ? highlight : nil
        let widget = story.widgetSummary?.replacingOccurrences(of: "**", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        story.widgetSummary = widget.isEmpty ? nil : widget
        // widgetShort must be short and contain the whole highlight, or the medium widget
        // falls back to a sentence from widgetSummary.
        let short = story.widgetShort?.replacingOccurrences(of: "**", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let shortIsValid = !short.isEmpty && short.count <= 90
            && (story.highlight.map { short.contains($0) } ?? true)
        story.widgetShort = shortIsValid ? short : nil
        return story
    }

    /// The term is optional: if it's empty or doesn't point at one of the stories, show none.
    static func validatedTerm(_ term: Term?, stories: [Story]) -> Term? {
        guard let term,
              !term.word.trimmingCharacters(in: .whitespaces).isEmpty,
              !term.definition.trimmingCharacters(in: .whitespaces).isEmpty,
              stories.contains(where: { $0.url == term.storyId })
        else { return nil }
        var cleaned = term
        let example = term.example?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        cleaned.example = example.isEmpty ? nil : example // the Word card simply skips a missing example
        return cleaned
    }

    // MARK: - Response types

    private struct MessageResponse: Decodable {
        struct Block: Decodable {
            let type: String
            let text: String?
        }
        let content: [Block]
        let stopReason: String?

        enum CodingKeys: String, CodingKey {
            case content
            case stopReason = "stop_reason"
        }
    }

    private struct BriefPayload: Decodable {
        let stories: [Story]
        let term: Term?
    }

    private struct ErrorBody: Decodable {
        struct Inner: Decodable { let message: String }
        let error: Inner
    }
}
