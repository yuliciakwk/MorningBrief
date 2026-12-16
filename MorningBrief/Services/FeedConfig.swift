import Foundation

/// When summaries refresh and which Claude model writes them.
nonisolated enum FeedConfig {
    // Each topic's feeds, AI instructions and colours live in Shared/SkimTopic.swift.

    /// Every enabled topic refreshes every day at this hour (24-hour clock, local time).
    static let refreshHour = 7

    /// Claude model used to write the summaries.
    static let model = "claude-haiku-5-5"
}
