import Foundation

/// Calls the Anthropic Messages API to turn ~20 headlines into 5 short stories.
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

    func writeBrief(from items: [FeedItem]) async throws -> [Story] {
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody(items))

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
        let stories = try JSONDecoder().decode(StoriesPayload.self, from: Data(text.utf8)).stories
        return try Self.validated(stories, allowedLinks: Set(items.map(\.link)))
    }

    // MARK: - Request

    private func requestBody(_ items: [FeedItem]) -> [String: Any] {
        [
            "model": model,
            "max_tokens": 16000,
            "system": Self.systemPrompt,
            "messages": [["role": "user", "content": Self.userPrompt(items)]],
            "output_config": [
                // Summarising headlines is simple, so low effort keeps it fast and cheap.
                "effort": "low",
                // Structured output: the API guarantees the reply matches this JSON schema.
                "format": ["type": "json_schema", "schema": Self.schema],
            ],
        ]
    }

    static let systemPrompt = """
    You write a short morning tech news brief for a busy computer science student. \
    You only use facts that appear in the headlines and descriptions you are given; never add \
    numbers, names or claims that aren't there.
    """

    static func userPrompt(_ items: [FeedItem]) -> String {
        let list = items.enumerated().map { index, item in
            let date = item.published?.formatted(.dateTime.month(.abbreviated).day()) ?? "unknown"
            return """
            [\(index + 1)] \(item.title)
            Feed: \(item.source) · Date: \(date)
            Link: \(item.link)
            Description: \(item.summary.isEmpty ? "(none)" : item.summary)
            """
        }.joined(separator: "\n\n")

        return """
        Here are today's tech headlines:

        \(list)

        Pick the 5 most important and distinct stories (no two about the same event). For each one:
        - topic: the best fit of "AI", "Robotics", "Apple", "Security", "Big Tech".
        - title: a short, plain headline (at most 60 characters, sentence case, no clickbait).
        - summary: 2–3 sentences. Wrap the 2–3 key facts (numbers, names, what changed) in **double asterisks**.
        - simple: the same story in plain English for someone outside tech, 2–3 sentences, with one \
        everyday comparison. You may bold 1–2 key phrases with **double asterisks**.
        - source: the original publication. Techmeme descriptions start with "Author / Outlet :", \
        so use that Outlet (e.g. "Julia Boorstin / CNBC :" → "CNBC"); otherwise use the feed name.
        - url: the item's Link, copied exactly.
        - date: the item's Date, like "Nov 18".
        - isBig: true for exactly one story, the most consequential of the day; false for the rest.
        Order the stories from most to least important.
        """
    }

    /// JSON schema for the reply: `{ "stories": [ { topic, title, summary, simple, source, url, date, isBig } ] }`.
    static var schema: [String: Any] { [
        "type": "object",
        "properties": [
            "stories": [
                "type": "array",
                "items": [
                    "type": "object",
                    "properties": [
                        "topic": ["type": "string", "enum": Topic.allCases.map(\.rawValue)],
                        "title": ["type": "string"],
                        "summary": ["type": "string"],
                        "simple": ["type": "string"],
                        "source": ["type": "string"],
                        "url": ["type": "string"],
                        "date": ["type": "string"],
                        "isBig": ["type": "boolean"],
                    ],
                    "required": ["topic", "title", "summary", "simple", "source", "url", "date", "isBig"],
                    "additionalProperties": false,
                ],
            ],
        ],
        "required": ["stories"],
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
        return stories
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

    private struct StoriesPayload: Decodable {
        let stories: [Story]
    }

    private struct ErrorBody: Decodable {
        struct Inner: Decodable { let message: String }
        let error: Inner
    }
}
