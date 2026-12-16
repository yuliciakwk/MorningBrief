import AppKit
import Foundation
import Observation
import WidgetKit

/// The screens the panel can show.
enum Screen: Hashable {
    case overview
    case story(Int)
    /// The Word card: today's term, its definition and an example.
    case word
    case done
    case settings
}

/// Whether a refresh is running or the last one failed.
enum LoadState: Equatable {
    case idle
    case loading
    /// "Refresh now" found the same headlines as the current brief, so Claude wasn't called.
    case upToDate
    case failed(String)
}

/// The single source of truth for the panel. Holds one brief per topic; the panel shows the
/// selected topic's.
///
/// `@Observable` makes SwiftUI watch this class: when a property that a view reads changes,
/// only the views that read it redraw. No `@Published` needed.
@Observable
final class BriefModel {
    /// Each topic's brief (sample stories until a real one is saved). See `brief` for the one shown.
    var briefs: [SkimTopic: Brief] = [:]
    /// The topic shown in the panel.
    private(set) var topic: SkimTopic = .tech
    /// Topics switched on in Settings, in fixed order. Saved to the App Group for the widget.
    var enabledTopics: [SkimTopic] = SkimTopic.defaultEnabled {
        didSet {
            SharedStore.enabledTopics = enabledTopics
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
    /// Politics regions switched on in Settings. Applied at the next update.
    var politicsRegions: Set<PoliticsRegion> = PoliticsRegion.defaultOn {
        didSet { SharedStore.politicsRegions = politicsRegions }
    }
    /// Saved to the App Group every time it changes, so the widget sees it and it survives relaunch.
    var progress: ProgressState {
        didSet {
            SharedStore.saveProgress(progress)
            if progress.readByBrief != oldValue.readByBrief { WidgetCenter.shared.reloadAllTimelines() }
        }
    }
    var screen: Screen = .overview
    /// Used to slide new screens in from the right (forward) or the left (back).
    var isNavigatingBack = false
    /// Which row the keyboard selection is on in the Overview list.
    var selectedIndex = 0
    /// The selection highlight only shows once you've used ↑/↓, so it doesn't look like a stuck hover.
    var isKeyboardSelecting = false
    /// Bumped each time the popover opens, so the root view can take keyboard focus again.
    var panelOpenCount = 0
    /// The tallest the panel may be on this screen (760pt, or less on small screens).
    var maxPanelHeight: CGFloat = Theme.panelSize.height
    /// Morning Skim (5 AM – 7 PM) or Night Skim (7 PM – 5 AM). Updated on its own at 5 and 19.
    var edition: Edition = .at(Date())
    var isNight: Bool { edition == .night }

    // Data loading
    var loadState: LoadState = .idle
    var hasAPIKey = Keychain.readAPIKey() != nil
    /// Why each topic's last summary attempt failed, in plain words (absent when it worked).
    var summaryErrors: [SkimTopic: String] = [:]
    /// The selected topic's summary error.
    var summaryError: String? { summaryErrors[topic] }
    /// True when macOS is hiding the menu bar icon, so the panel can't open from it.
    var isMenuBarIconHidden = false
    /// Claude API calls made this calendar month (shown in Settings).
    var apiCallsThisMonth = SharedStore.apiCallsThisMonth()
    var useSampleData: Bool {
        didSet {
            SharedStore.useSampleDataSetting = useSampleData
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    @ObservationIgnored private var dailyRefreshTask: Task<Void, Never>?
    @ObservationIgnored private var editionTask: Task<Void, Never>?
    /// Counts the 3 seconds a story must stay open before it's marked read.
    @ObservationIgnored private var readTimer: Task<Void, Never>?
    /// How long a story must be on screen (with the panel open) to count as read.
    static let readDelay: Duration = .seconds(3)
    /// The day you tapped "Read yesterday's Skim" (or opened an older story from the widget),
    /// so reopening doesn't ask again.
    private var choseYesterdayOn: String?
    @ObservationIgnored private var isPanelOpen = false
    /// When we last retried summaries on our own, so a failing API isn't called more than every 30 min.
    @ObservationIgnored private var lastSummaryRetry: Date?
    static let summaryRetryInterval: TimeInterval = 30 * 60

    init() {
        progress = SharedStore.loadProgress()
        // Sample data is on until you add an API key (or turn it off in Settings).
        useSampleData = SharedStore.useSampleDataSetting ?? (Keychain.readAPIKey() == nil)
        // didSet doesn't run in init: save the choice so the widget (which can't read the
        // Keychain) uses the same brief as the panel.
        if SharedStore.useSampleDataSetting == nil { SharedStore.useSampleDataSetting = useSampleData }
        enabledTopics = SharedStore.enabledTopics
        politicsRegions = SharedStore.politicsRegions
        topic = SharedStore.selectedTopic.flatMap { enabledTopics.contains($0) ? $0 : nil } ?? enabledTopics[0]
        loadCachedBrief()
    }

    // MARK: - Derived values (computed from the stored ones above)

    /// The selected topic's brief.
    var brief: Brief { brief(for: topic) }

    func brief(for topic: SkimTopic) -> Brief { briefs[topic] ?? SampleData.brief(topic) }

    /// True before 7:00 AM when the selected topic only has yesterday's brief ("Not ready yet").
    var isWaitingForToday: Bool {
        guard !useSampleData, brief.kind != .sample, !brief.isToday else { return false }
        let now = Date()
        return Calendar.current.component(.hour, from: now) < FeedConfig.refreshHour
            && choseYesterdayOn != DayKey.string(for: now)
    }

    var stories: [Story] { brief.stories }
    var readStoryIDs: Set<String> { progress.readIDs(for: brief.id) }
    var readCount: Int { stories.filter { readStoryIDs.contains($0.id) }.count }
    var allRead: Bool { !stories.isEmpty && readCount == stories.count }

    func isRead(_ story: Story) -> Bool { readStoryIDs.contains(story.id) }

    /// The first story you haven't read yet, or nil when you've read them all.
    var firstUnreadIndex: Int? { stories.firstIndex { !isRead($0) } }

    var preferSimple: Bool {
        get { progress.preferSimple }
        set { progress.preferSimple = newValue }
    }

    /// The last story in the brief, so the button says "Finish".
    func isLastStory(_ index: Int) -> Bool { index == stories.count - 1 }

    /// Night Skim shows at most two stories: the first unread one and the next unread one.
    /// If everything is read, it shows the lead story again.
    var nightStoryIndices: [Int] {
        let unread = stories.indices.filter { !isRead(stories[$0]) }
        if unread.isEmpty { return stories.firstIndex(where: \.isBig).map { [$0] } ?? (stories.isEmpty ? [] : [0]) }
        return Array(unread.prefix(2))
    }

    /// A new brief is waiting in some enabled topic that you haven't opened yet (menu bar dot).
    var hasUnseenBrief: Bool {
        enabledTopics.contains { topic in
            let brief = brief(for: topic)
            let read = progress.readIDs(for: brief.id)
            return brief.isToday && !brief.stories.allSatisfy { read.contains($0.id) } && !progress.hasSeen(brief.id)
        }
    }

    // MARK: - Topics

    /// Switches the panel to another enabled topic (the switcher, or a widget link).
    func selectTopic(_ newTopic: SkimTopic) {
        guard enabledTopics.contains(newTopic), newTopic != topic else { return }
        topic = newTopic
        SharedStore.selectedTopic = newTopic
        if isPanelOpen { progress.markSeen(brief.id) }
        selectedIndex = 0
        isKeyboardSelecting = false
        restorePosition()
    }

    /// The Settings switches. The last enabled topic can't be turned off.
    func setTopic(_ changed: SkimTopic, enabled on: Bool) {
        var set = Set(enabledTopics)
        if on { set.insert(changed) } else { set.remove(changed) }
        guard !set.isEmpty else { return }
        enabledTopics = SkimTopic.allCases.filter(set.contains)
        if !enabledTopics.contains(topic) {
            topic = enabledTopics[0]
            SharedStore.selectedTopic = topic
        }
        if on { refreshIfNeeded() } // fetch a newly enabled topic right away
    }

    /// The Politics region switches. At least one stays on. Applied at the next update.
    func setRegion(_ region: PoliticsRegion, enabled on: Bool) {
        var set = politicsRegions
        if on { set.insert(region) } else { set.remove(region) }
        guard !set.isEmpty else { return }
        politicsRegions = set
    }

    // MARK: - Navigation

    /// "Start reading" / "Continue with story N" / "See today's progress".
    func startOrContinue() {
        if let index = firstUnreadIndex { go(to: .story(index)) } else { go(to: .done) }
    }

    func open(_ index: Int) {
        guard stories.indices.contains(index) else { return }
        selectedIndex = index
        go(to: .story(index))
    }

    /// Always the next story in order (1 → 2 → 3 → 4 → 5), read or not. After the last: Done.
    /// Moving on doesn't mark anything read; only the 3-second timer does.
    func next() {
        guard case .story(let index) = screen else { return }
        if index + 1 < stories.count {
            go(to: .story(index + 1))
        } else {
            go(to: .done)
        }
    }

    /// Always the previous story in order.
    func previous() {
        guard case .story(let index) = screen, index > 0 else { return }
        go(to: .story(index - 1), back: true)
    }

    func backToOverview() {
        if case .story(let index) = screen { selectedIndex = index }
        go(to: .overview, back: true)
    }

    /// Opens the Word card (tapping the term in the app or the widget).
    func openWord() {
        choseYesterdayOn = DayKey.today()
        go(to: brief.term == nil ? .overview : .word)
    }

    /// "Review today's stories" on the Done screen.
    func reviewStories() {
        go(to: .overview, back: true)
    }

    func openSettings() { go(to: .settings) }

    /// Opens System Settings → Menu Bar, where "Allow in the Menu Bar" lists Skim.
    func openMenuBarSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    func moveSelection(by delta: Int) {
        // In the morning you move through all 5 rows; at night through the (up to) 2 stories shown.
        let choices = isNight ? nightStoryIndices : Array(stories.indices)
        guard !choices.isEmpty else { return }
        let position = choices.firstIndex(of: selectedIndex)
        if isKeyboardSelecting, let position {
            selectedIndex = choices[min(max(position + delta, 0), choices.count - 1)]
        } else if position == nil {
            selectedIndex = choices[0]
        }
        isKeyboardSelecting = true // the first press just shows the highlight
    }

    /// "From: {headline}" on the Word card opens the story the word comes from.
    func openTermStory() {
        if let story = brief.termStory { openStory(id: story.id) }
    }

    /// Opens a story from a `morningbrief://story/{id}` link (the widget).
    func openStory(id: String) {
        choseYesterdayOn = DayKey.today()
        if let index = stories.firstIndex(where: { $0.id == id }) {
            open(index)
        } else {
            go(to: .overview)
        }
    }

    /// Re-checks the time of day and switches between Morning and Night Skim.
    func updateEdition(now: Date = Date()) {
        let current = Edition.at(now)
        if current != edition { edition = current }
    }

    func panelDidOpen() {
        panelOpenCount += 1
        isPanelOpen = true
        updateEdition()
        progress.markSeen(brief.id)
        refreshIfNeeded()
        startReadTimer() // reopening the panel on a story starts its 3 seconds again
    }

    func panelDidClose() {
        isPanelOpen = false
        isKeyboardSelecting = false
        readTimer?.cancel() // time with the panel closed doesn't count
    }

    // MARK: - Loading and refreshing

    /// Call once at launch: refresh if the cache is stale, and schedule the 7:00 AM refreshes.
    func start() {
        refreshIfNeeded()
        scheduleDailyRefresh()
        scheduleEditionChanges()
    }

    /// Flips to Night Skim at 7:00 PM and back at 5:00 AM, even while the panel is open.
    private func scheduleEditionChanges() {
        editionTask?.cancel()
        editionTask = Task {
            while !Task.isCancelled {
                let next = Edition.nextSwitch(after: Date())
                try? await Task.sleep(for: .seconds(max(1, next.timeIntervalSinceNow + 1)))
                guard !Task.isCancelled else { return }
                updateEdition()
            }
        }
    }

    /// Shows every topic's cached brief (or sample data) immediately, so the panel is never blank.
    func loadCachedBrief() {
        // Same rule as the widget; before a topic's first real brief is saved, show its samples.
        for topic in SkimTopic.allCases {
            briefs[topic] = SharedStore.briefToShow(topic, useSampleData: useSampleData) ?? SampleData.brief(topic)
        }
        restorePosition()
    }

    /// Fetches each enabled topic that needs it: topics never fetched (any time), topics with an
    /// older brief (from 7:00 AM), and today's headlines-only briefs (Claude failed, e.g. the Mac
    /// slept mid-request: retried after wake or when the panel opens, at most every 30 minutes).
    func refreshIfNeeded(now: Date = Date()) {
        updateEdition(now: now)
        let today = DayKey.string(for: now)
        if useSampleData {
            if enabledTopics.contains(where: { brief(for: $0).day != today }) { loadCachedBrief() } // keep samples dated today
            return
        }
        let neverFetched = enabledTopics.filter { brief(for: $0).kind == .sample }
        let olderThanToday = enabledTopics.filter { brief(for: $0).kind != .sample && brief(for: $0).day != today }
        let headlinesOnly = enabledTopics.filter { brief(for: $0).day == today && brief(for: $0).kind == .headlines }

        var due = neverFetched
        if Calendar.current.component(.hour, from: now) >= FeedConfig.refreshHour { due += olderThanToday }
        if !headlinesOnly.isEmpty, hasAPIKey,
           lastSummaryRetry.map({ now.timeIntervalSince($0) >= Self.summaryRetryInterval }) ?? true {
            lastSummaryRetry = now
            due += headlinesOnly
        }
        if !due.isEmpty { refresh(due) }
    }

    /// Fetches the given topics now (default: every enabled topic), in parallel: one Claude call
    /// per topic at most. On failure a topic keeps its last brief and the panel shows a Retry banner.
    func refresh(_ only: [SkimTopic]? = nil) {
        let topics = only ?? enabledTopics
        guard loadState != .loading, !useSampleData, !topics.isEmpty else { return }
        loadState = .loading
        let apiKey = Keychain.readAPIKey()
        let regions = politicsRegions
        Task {
            defer { apiCallsThisMonth = SharedStore.apiCallsThisMonth() }
            // A task group runs one pipeline per topic at the same time and collects the results.
            let results = await withTaskGroup(of: (SkimTopic, Result<BriefService.Outcome, Error>).self) { group in
                for topic in topics {
                    group.addTask {
                        do {
                            return (topic, .success(try await BriefService.makeBrief(topic: topic, regions: regions, apiKey: apiKey)))
                        } catch {
                            return (topic, .failure(error))
                        }
                    }
                }
                var all: [(SkimTopic, Result<BriefService.Outcome, Error>)] = []
                for await result in group { all.append(result) }
                return all
            }

            var failures: [String] = []
            var anythingNew = false
            var shownTopicChanged = false
            for (topic, result) in results {
                switch result {
                case .success(.updated(let newBrief, let error)):
                    shownTopicChanged = shownTopicChanged || (topic == self.topic && newBrief.id != brief.id)
                    briefs[topic] = newBrief
                    summaryErrors[topic] = error
                    anythingNew = true
                case .success(.upToDate):
                    let current = brief(for: topic)
                    if current.kind == .sample || !current.isToday {
                        briefs[topic] = SharedStore.briefToShow(topic, useSampleData: false) ?? current
                    }
                case .failure(let error):
                    failures.append(topics.count > 1 ? "\(topic.name): \(error.localizedDescription)" : error.localizedDescription)
                }
            }
            if isPanelOpen { progress.markSeen(brief.id) } // you're looking at it
            loadState = !failures.isEmpty ? .failed(failures.joined(separator: " ")) : anythingNew ? .idle : .upToDate
            if shownTopicChanged, screen != .settings { restorePosition() }
        }
    }

    /// "Read yesterday's Skim" on the Not ready screen.
    func readPreviousBrief() {
        choseYesterdayOn = DayKey.today()
        go(to: .overview, back: true)
    }

    private func scheduleDailyRefresh() {
        dailyRefreshTask?.cancel()
        dailyRefreshTask = Task {
            while !Task.isCancelled {
                let next = Self.nextRefreshDate(after: Date())
                // Task.sleep uses ContinuousClock, which keeps counting while the Mac sleeps,
                // so a missed 7:00 AM fires right after wake.
                try? await Task.sleep(for: .seconds(max(1, next.timeIntervalSinceNow)))
                guard !Task.isCancelled else { return }
                refreshIfNeeded()
            }
        }
    }

    static func nextRefreshDate(after date: Date) -> Date {
        Calendar.current.nextDate(
            after: date,
            matching: DateComponents(hour: FeedConfig.refreshHour, minute: 0),
            matchingPolicy: .nextTime
        ) ?? date.addingTimeInterval(24 * 60 * 60)
    }

    // MARK: - Settings

    func saveAPIKey(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try Keychain.saveAPIKey(trimmed)
        hasAPIKey = true
        setSampleData(false)
    }

    func removeAPIKey() {
        Keychain.deleteAPIKey()
        hasAPIKey = false
    }

    func setSampleData(_ on: Bool) {
        useSampleData = on
        loadState = .idle
        let current = screen
        loadCachedBrief()
        screen = current // stay on the Settings screen
        refreshIfNeeded()
    }

    // MARK: - Private helpers

    private func go(to newScreen: Screen, back: Bool = false) {
        isNavigatingBack = back
        screen = newScreen
        savePosition()
        startReadTimer()
    }

    private func markRead(_ index: Int) {
        guard stories.indices.contains(index) else { return }
        progress.markRead(stories[index], in: brief)
    }

    /// If a story is on screen and the panel is open, marks it read after 3 seconds.
    /// Leaving the story or closing the panel cancels the timer.
    private func startReadTimer() {
        readTimer?.cancel()
        guard isPanelOpen, case .story(let index) = screen,
              stories.indices.contains(index), !isRead(stories[index]) else { return }
        let briefID = brief.id
        readTimer = Task {
            try? await Task.sleep(for: Self.readDelay)
            // Still the same story, same brief, panel still open? Then it counts as read.
            guard !Task.isCancelled, isPanelOpen, screen == .story(index), brief.id == briefID else { return }
            markRead(index)
        }
    }

    // MARK: - Resume where you left off

    private func savePosition() {
        let resume: ProgressState.Resume? = switch screen {
        case .overview: .init(briefID: brief.id, screen: "overview", storyIndex: selectedIndex)
        case .story(let index): .init(briefID: brief.id, screen: "story", storyIndex: index)
        case .done: .init(briefID: brief.id, screen: "done", storyIndex: 0)
        case .settings, .word: nil // don't reopen into Settings or the Word card
        }
        if let resume { progress.resume = resume }
    }

    /// Goes back to the saved screen, but only if it belongs to the brief we're showing.
    func restorePosition() {
        guard let resume = progress.resume, resume.briefID == brief.id else {
            screen = .overview
            selectedIndex = 0
            return
        }
        switch resume.screen {
        case "story" where stories.indices.contains(resume.storyIndex):
            screen = .story(resume.storyIndex)
        case "done":
            screen = .done
        default:
            screen = .overview
            selectedIndex = stories.indices.contains(resume.storyIndex) ? resume.storyIndex : 0
        }
        startReadTimer()
    }
}
