import Foundation

/// Everything the app remembers about your reading: XP, streak, what's read, where you left off.
/// It's one Codable value so it can be saved as a single JSON blob that the widget can read too.
nonisolated struct ProgressState: Codable, Hashable, Sendable {
    static let xpPerStory = 20
    static let xpPerBigStory = 40
    static let xpPerLevel = 500

    var totalXP = 0
    /// XP earned per calendar day ("yyyy-MM-dd" → XP).
    var xpByDay: [String: Int] = [:]
    /// Days whose brief you finished.
    var completedDays: Set<String> = []
    /// Story IDs you've read, per brief ID.
    var readByBrief: [String: [String]] = [:]
    /// Remembers whether you last picked "Explain it simply".
    var preferSimple = false
    /// Where you were when the panel closed, so reopening returns there.
    var resume: Resume?
    /// The last brief you opened the panel for (drives the menu bar dot).
    var lastSeenBriefID: String?

    struct Resume: Codable, Hashable, Sendable {
        var briefID: String
        var screen: String      // "overview", "story" or "done"
        var storyIndex: Int
    }

    // MARK: - Levels

    var level: Int { totalXP / Self.xpPerLevel + 1 }
    var xpIntoLevel: Int { totalXP % Self.xpPerLevel }
    var xpToNextLevel: Int { Self.xpPerLevel - xpIntoLevel }
    func xpEarned(on day: String) -> Int { xpByDay[day] ?? 0 }

    // MARK: - Reading

    func readIDs(for briefID: String) -> Set<String> { Set(readByBrief[briefID] ?? []) }

    /// Marks a story read and awards XP. Returns false if it was already read (no double XP).
    @discardableResult
    mutating func markRead(_ story: Story, in brief: Brief, now: Date = Date()) -> Bool {
        var read = readByBrief[brief.id] ?? []
        guard !read.contains(story.id) else { return false }
        read.append(story.id)
        readByBrief[brief.id] = read

        let xp = story.isBig ? Self.xpPerBigStory : Self.xpPerStory
        totalXP += xp
        xpByDay[DayKey.string(for: now), default: 0] += xp

        if brief.stories.allSatisfy({ read.contains($0.id) }) {
            completedDays.insert(brief.day)
        }
        // Keep only the last two weeks of read lists so the saved file stays small.
        if readByBrief.count > 14 {
            for key in readByBrief.keys.sorted().dropLast(14) { readByBrief[key] = nil }
        }
        return true
    }

    // MARK: - Streak

    /// Consecutive finished weekdays, counting back from today. Weekends never break the streak,
    /// and an unfinished *today* doesn't either (the day isn't over yet).
    func streak(asOf now: Date = Date(), calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: now)
        if !completedDays.contains(DayKey.string(for: day, calendar: calendar)) {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var count = 0
        for _ in 0..<3650 {
            if completedDays.contains(DayKey.string(for: day, calendar: calendar)) {
                count += 1
            } else if !calendar.isDateInWeekend(day) {
                break
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    /// The last `count` days (oldest first) for the activity grid.
    func recentDays(count: Int = 28, asOf now: Date = Date(), calendar: Calendar = .current) -> [ActivityDay] {
        let today = calendar.startOfDay(for: now)
        return (0..<count).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let key = DayKey.string(for: date, calendar: calendar)
            return ActivityDay(
                id: key,
                date: date,
                isDone: completedDays.contains(key),
                isWeekend: calendar.isDateInWeekend(date),
                isToday: offset == 0
            )
        }
    }
}

nonisolated struct ActivityDay: Identifiable, Hashable, Sendable {
    let id: String
    let date: Date
    let isDone: Bool
    let isWeekend: Bool
    let isToday: Bool
}
