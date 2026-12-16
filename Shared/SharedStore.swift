import Foundation
import os

/// Reads and writes data that the app and the widget share through the App Group.
///
/// - Progress (XP, streak, read stories) lives in the App Group's UserDefaults.
/// - The brief itself is a JSON file in the App Group's shared folder.
nonisolated enum SharedStore {
    /// Read from Info.plist (MBAppGroupID), which the build fills in from the same setting as the
    /// entitlements, so the app, the widget and the code can never disagree: "<TeamID>.com.yulikwok.morningbrief".
    static let appGroupID = Bundle.main.object(forInfoDictionaryKey: "MBAppGroupID") as? String ?? ""
    /// The group used before v1.0 (2): a plain "group." ID the widget wasn't allowed to open.
    static let legacyAppGroupID = "group.com.yulikwok.morningbrief"

    static let log = Logger(subsystem: "com.yulikwok.morningbrief", category: "AppGroup")

    static let progressKey = "progress.v1"
    /// Tech's files (each topic has its own: see `SkimTopic.briefFile`).
    static let briefFile = SkimTopic.tech.briefFile
    static let previousBriefFile = SkimTopic.tech.previousBriefFile

    /// `UserDefaults(suiteName:)` points at the App Group's settings instead of the app's own.
    /// Falls back to the app's own defaults if the App Group isn't set up (e.g. unsigned builds).
    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    /// The shared folder both targets can read. Falls back to the app's own container.
    static var containerURL: URL {
        if let url = sharedContainerURL { return url }
        let fallback = URL.applicationSupportDirectory.appending(path: "MorningBrief", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
        return fallback
    }

    /// The App Group folder, or nil if this target isn't allowed into the group.
    static var sharedContainerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    /// Logs (Console.app, subsystem com.yulikwok.morningbrief) whether this target can reach the
    /// shared folder and the brief file. Call once per launch in the app and per timeline in the widget.
    static func logContainerStatus(_ target: String) {
        guard let url = sharedContainerURL else {
            log.error("\(target, privacy: .public): containerURL(forSecurityApplicationGroupIdentifier: \(appGroupID, privacy: .public)) returned nil. Using a private folder, so the app and widget will NOT share data.")
            return
        }
        let path = url.appending(path: briefFile).path
        let exists = FileManager.default.fileExists(atPath: path)
        let readable = FileManager.default.isReadableFile(atPath: path)
        log.notice("\(target, privacy: .public): App Group \(appGroupID, privacy: .public) → \(url.path, privacy: .public). brief.json exists: \(exists), readable: \(readable)")
    }

    /// One-time copy of the brief, progress and settings from the old group into the new one.
    /// App only (the widget isn't entitled to the old group). Does nothing once the new group has data.
    static func migrateFromLegacyGroupIfNeeded() {
        let fm = FileManager.default
        guard appGroupID != legacyAppGroupID,
              let newURL = sharedContainerURL,
              let oldURL = fm.containerURL(forSecurityApplicationGroupIdentifier: legacyAppGroupID),
              !fm.fileExists(atPath: newURL.appending(path: briefFile).path),
              defaults.object(forKey: progressKey) == nil
        else { return }

        for file in [briefFile, previousBriefFile] { // only Tech existed back then
            try? fm.copyItem(at: oldURL.appending(path: file), to: newURL.appending(path: file))
        }
        if let old = UserDefaults(suiteName: legacyAppGroupID) {
            for key in [progressKey, useSampleDataKey, apiUsageKey] {
                if let value = old.object(forKey: key) { defaults.set(value, forKey: key) }
            }
        }
        log.notice("Copied brief and progress from \(legacyAppGroupID, privacy: .public) to \(appGroupID, privacy: .public)")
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

    /// The one rule for which brief to show, used by both the panel and the widget so they always
    /// agree: fresh sample stories in sample mode, otherwise the topic's saved real brief (a saved
    /// sample brief doesn't count). nil means no real brief has been saved for that topic yet.
    static func briefToShow(_ topic: SkimTopic, useSampleData: Bool) -> Brief? {
        if useSampleData { return SampleData.brief(topic) }
        let saved = loadBrief(topic)
        if let saved, saved.kind != .sample { return saved }
        let path = containerURL.appending(path: topic.briefFile).path
        if saved == nil, FileManager.default.fileExists(atPath: path) {
            log.error("brief.json exists at \(path, privacy: .public) but couldn't be read or decoded")
        }
        return nil
    }

    /// What the widget should show. The app always saves its sample-mode choice (see BriefModel),
    /// so the widget follows the same setting as the panel. The widget never fetches news itself.
    static func briefForWidget(_ topic: SkimTopic) -> Brief? {
        briefToShow(topic, useSampleData: useSampleDataSetting == true)
    }

    // MARK: - Topics

    static let enabledTopicsKey = "topics.enabled"
    static let politicsRegionsKey = "topics.politicsRegions"
    static let selectedTopicKey = "topics.selected"

    /// The topics switched on in Settings, in their fixed order. Tech only until changed.
    static var enabledTopics: [SkimTopic] {
        get {
            let saved = (defaults.stringArray(forKey: enabledTopicsKey) ?? []).compactMap(SkimTopic.init(rawValue:))
            let ordered = SkimTopic.allCases.filter(saved.contains)
            return ordered.isEmpty ? SkimTopic.defaultEnabled : ordered
        }
        set { defaults.set(newValue.map(\.rawValue), forKey: enabledTopicsKey) }
    }

    /// Politics regions switched on in Settings. Canada and World until changed.
    static var politicsRegions: Set<PoliticsRegion> {
        get {
            let saved = Set((defaults.stringArray(forKey: politicsRegionsKey) ?? []).compactMap(PoliticsRegion.init(rawValue:)))
            return saved.isEmpty ? PoliticsRegion.defaultOn : saved
        }
        set { defaults.set(PoliticsRegion.allCases.filter(newValue.contains).map(\.rawValue), forKey: politicsRegionsKey) }
    }

    /// The topic last shown in the panel, so it reopens there.
    static var selectedTopic: SkimTopic? {
        get { defaults.string(forKey: selectedTopicKey).flatMap(SkimTopic.init(rawValue:)) }
        set { defaults.set(newValue?.rawValue, forKey: selectedTopicKey) }
    }

    // MARK: - API usage

    static let apiUsageKey = "apiUsage.v1"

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

    /// A topic's most recent brief, or nil if nothing has been fetched for it yet.
    static func loadBrief(_ topic: SkimTopic) -> Brief? { load(topic.briefFile) }

    /// The topic's brief before the current one.
    static func loadPreviousBrief(_ topic: SkimTopic) -> Brief? { load(topic.previousBriefFile) }

    /// Saves a new brief in its topic's file. If it's for a new day, the old one is kept as the
    /// previous brief.
    static func saveBrief(_ brief: Brief) {
        let topic = brief.topic
        if let current = loadBrief(topic), current.day != brief.day, current.kind != .sample {
            write(current, to: topic.previousBriefFile)
        }
        write(brief, to: topic.briefFile)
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
