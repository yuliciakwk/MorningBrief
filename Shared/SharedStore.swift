import Foundation

/// Reads and writes data that the app and the widget share through the App Group.
///
/// - Progress (XP, streak, read stories) lives in the App Group's UserDefaults.
/// - The brief itself is a JSON file in the App Group's shared folder.
nonisolated enum SharedStore {
    static let appGroupID = "group.com.yulikwok.morningbrief"

    private static let progressKey = "progress.v1"
    private static let briefFile = "brief.json"
    private static let previousBriefFile = "brief-previous.json"

    /// `UserDefaults(suiteName:)` points at the App Group's settings instead of the app's own.
    /// Falls back to the app's own defaults if the App Group isn't set up (e.g. unsigned builds).
    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    /// The shared folder both targets can read. Falls back to the app's own container.
    static var containerURL: URL {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            return url
        }
        let fallback = URL.applicationSupportDirectory.appending(path: "MorningBrief", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
        return fallback
    }

    // MARK: - Progress

    static func loadProgress() -> ProgressState {
        guard let data = defaults.data(forKey: progressKey),
              let progress = try? JSONDecoder().decode(ProgressState.self, from: data)
        else { return ProgressState() }
        return progress
    }

    static func saveProgress(_ progress: ProgressState) {
        guard let data = try? JSONEncoder().encode(progress) else { return }
        defaults.set(data, forKey: progressKey)
    }

    // MARK: - Sample data setting

    static let useSampleDataKey = "useSampleData"

    /// nil means "never chosen" (the app then decides based on whether an API key exists).
    static var useSampleDataSetting: Bool? {
        get { defaults.object(forKey: useSampleDataKey) as? Bool }
        set { defaults.set(newValue, forKey: useSampleDataKey) }
    }

    /// What the widget should show: sample data in sample mode, otherwise the cached brief.
    static func briefForDisplay() -> Brief {
        if useSampleDataSetting ?? true { return SampleData.brief() }
        return loadBrief() ?? SampleData.brief()
    }

    // MARK: - API usage

    private static let apiUsageKey = "apiUsage.v1"

    /// "yyyy-MM", the month the counter belongs to.
    private static func monthKey(for date: Date) -> String {
        String(DayKey.string(for: date).prefix(7))
    }

    /// How many Claude API calls were made this calendar month (resets on the 1st).
    static func apiCallsThisMonth(now: Date = Date()) -> Int {
        guard let usage = defaults.dictionary(forKey: apiUsageKey),
              usage["month"] as? String == monthKey(for: now) else { return 0 }
        return usage["count"] as? Int ?? 0
    }

    static func recordAPICall(now: Date = Date()) {
        let count = apiCallsThisMonth(now: now) + 1
        defaults.set(["month": monthKey(for: now), "count": count], forKey: apiUsageKey)
    }

    // MARK: - Brief cache

    /// The most recent brief, or nil if nothing has been fetched yet.
    static func loadBrief() -> Brief? { load(briefFile) }

    /// The brief before the current one ("read yesterday's brief").
    static func loadPreviousBrief() -> Brief? { load(previousBriefFile) }

    /// Saves a new brief. If it's for a new day, the old one is kept as the previous brief.
    static func saveBrief(_ brief: Brief) {
        if let current = loadBrief(), current.day != brief.day, current.kind != .sample {
            write(current, to: previousBriefFile)
        }
        write(brief, to: briefFile)
    }

    private static func load(_ file: String) -> Brief? {
        let url = containerURL.appending(path: file)
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(Brief.self, from: data)
    }

    private static func write(_ brief: Brief, to file: String) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(brief) else { return }
        try? data.write(to: containerURL.appending(path: file), options: .atomic)
    }
}
