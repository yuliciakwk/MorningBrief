import Foundation
import Observation
import WidgetKit

/// The screens the panel can show.
enum Screen: Hashable {
    case overview
    case story(Int)
    case done
    case settings
}

/// Whether a refresh is running or the last one failed.
enum LoadState: Equatable {
    case idle
    case loading
    case failed(String)
}

/// The single source of truth for the panel.
///
/// `@Observable` makes SwiftUI watch this class: when a property that a view reads changes,
/// only the views that read it redraw. No `@Published` needed.
@Observable
final class BriefModel {
    var brief: Brief = SampleData.brief()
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
    /// Morning Brief (5 AM – 7 PM) or Night Brief (7 PM – 5 AM). Updated on its own at 5 and 19.
    var edition: Edition = .at(Date())
    var isNight: Bool { edition == .night }

    // Data loading
    var loadState: LoadState = .idle
    /// True before 7:00 AM when only yesterday's brief is available ("Not ready yet" screen).
    var isWaitingForToday = false
    var hasAPIKey = Keychain.readAPIKey() != nil
    var useSampleData: Bool {
        didSet {
            SharedStore.useSampleDataSetting = useSampleData
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    @ObservationIgnored private var dailyRefreshTask: Task<Void, Never>?
    @ObservationIgnored private var editionTask: Task<Void, Never>?
    /// The day you tapped "Read yesterday's brief", so reopening doesn't ask again.
    @ObservationIgnored private var choseYesterdayOn: String?
    @ObservationIgnored private var isPanelOpen = false

    init() {
        progress = SharedStore.loadProgress()
        // Sample data is on until you add an API key (or turn it off in Settings).
        useSampleData = SharedStore.useSampleDataSetting ?? (Keychain.readAPIKey() == nil)
        loadCachedBrief()
    }

    // MARK: - Derived values (computed from the stored ones above)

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

    /// True when this story is unread and every other one is read, so the button says "Finish".
    func isLastUnread(_ index: Int) -> Bool {
        guard stories.indices.contains(index), !isRead(stories[index]) else { return false }
        return stories.indices.allSatisfy { $0 == index || isRead(stories[$0]) }
    }

    /// Night Brief shows at most two stories: the first unread one and the next unread one.
    /// If everything is read, it shows the lead story again.
    var nightStoryIndices: [Int] {
        let unread = stories.indices.filter { !isRead(stories[$0]) }
        if unread.isEmpty { return stories.firstIndex(where: \.isBig).map { [$0] } ?? (stories.isEmpty ? [] : [0]) }
        return Array(unread.prefix(2))
    }

    /// A new brief is waiting that you haven't opened the panel for yet (menu bar dot).
    var hasUnseenBrief: Bool {
        brief.isToday && !allRead && progress.lastSeenBriefID != brief.id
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

    /// Marks the current story read, then moves to the next unread one (or Done).
    func next() {
        guard case .story(let index) = screen else { return }
        let wasAlreadyRead = isRead(stories[index])
        markRead(index)
        if let nextIndex = nextUnread(after: index) {
            go(to: .story(nextIndex))
        } else if wasAlreadyRead, index + 1 < stories.count {
            // Reviewing a finished brief: just step through the stories in order.
            go(to: .story(index + 1))
        } else {
            go(to: .done)
        }
    }

    func previous() {
        guard case .story(let index) = screen, index > 0 else { return }
        markRead(index)
        go(to: .story(index - 1), back: true)
    }

    func backToOverview() {
        if case .story(let index) = screen {
            markRead(index)
            selectedIndex = index
        }
        go(to: .overview, back: true)
    }

    /// "Review today's stories" on the Done screen.
    func reviewStories() {
        go(to: .overview, back: true)
    }

    func openSettings() { go(to: .settings) }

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

    /// Opens the story that today's word comes from.
    func openTermStory() {
        if let story = brief.termStory { openStory(id: story.id) }
    }

    /// Opens a story from a `morningbrief://story/{id}` link (the widget).
    func openStory(id: String) {
        isWaitingForToday = false
        if let index = stories.firstIndex(where: { $0.id == id }) {
            open(index)
        } else {
            go(to: .overview)
        }
    }

    /// Re-checks the time of day and switches between Morning and Night Brief.
    func updateEdition(now: Date = Date()) {
        let current = Edition.at(now)
        if current != edition { edition = current }
    }

    func panelDidOpen() {
        panelOpenCount += 1
        isPanelOpen = true
        updateEdition()
        progress.lastSeenBriefID = brief.id
        refreshIfNeeded()
    }

    func panelDidClose() {
        isPanelOpen = false
        isKeyboardSelecting = false
    }

    // MARK: - Loading and refreshing

    /// Call once at launch: refresh if the cache is stale, and schedule the 7:00 AM refreshes.
    func start() {
        refreshIfNeeded()
        scheduleDailyRefresh()
        scheduleEditionChanges()
    }

    /// Flips to Night Brief at 7:00 PM and back at 5:00 AM, even while the panel is open.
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

    /// Shows the cached brief (or sample data) immediately, so the panel is never blank.
    func loadCachedBrief() {
        if !useSampleData, let cached = SharedStore.loadBrief(), cached.kind != .sample {
            brief = cached
        } else {
            brief = SampleData.brief()
        }
        restorePosition()
    }

    /// Refreshes when the brief is older than today, but not before 7:00 AM.
    func refreshIfNeeded(now: Date = Date()) {
        updateEdition(now: now)
        if useSampleData {
            if !brief.isToday { loadCachedBrief() } // keep the sample's date current
            isWaitingForToday = false
            return
        }
        guard brief.kind == .sample || !brief.isToday else { return }

        let hour = Calendar.current.component(.hour, from: now)
        let haveOlderBrief = brief.kind != .sample
        if hour < FeedConfig.refreshHour && haveOlderBrief {
            isWaitingForToday = choseYesterdayOn != DayKey.string(for: now)
        } else {
            refresh()
        }
    }

    /// Fetches a new brief now. On failure, keeps showing the last one with a Retry banner.
    func refresh() {
        guard loadState != .loading, !useSampleData else { return }
        loadState = .loading
        Task {
            do {
                let newBrief = try await BriefService.makeBrief(apiKey: Keychain.readAPIKey())
                brief = newBrief
                if isPanelOpen { progress.lastSeenBriefID = newBrief.id } // you're looking at it
                isWaitingForToday = false
                loadState = .idle
                if screen != .settings { restorePosition() }
            } catch {
                loadState = .failed(error.localizedDescription)
            }
        }
    }

    /// "Read yesterday's brief" on the Not ready screen.
    func readPreviousBrief() {
        choseYesterdayOn = DayKey.today()
        isWaitingForToday = false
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
        isWaitingForToday = false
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
    }

    private func markRead(_ index: Int) {
        guard stories.indices.contains(index) else { return }
        progress.markRead(stories[index], in: brief)
    }

    /// Looks after `index` first, then wraps around to the start, skipping read stories.
    private func nextUnread(after index: Int) -> Int? {
        let order = Array(stories.indices.dropFirst(index + 1)) + Array(stories.indices.prefix(index))
        return order.first { !isRead(stories[$0]) }
    }

    // MARK: - Resume where you left off

    private func savePosition() {
        let resume: ProgressState.Resume? = switch screen {
        case .overview: .init(briefID: brief.id, screen: "overview", storyIndex: selectedIndex)
        case .story(let index): .init(briefID: brief.id, screen: "story", storyIndex: index)
        case .done: .init(briefID: brief.id, screen: "done", storyIndex: 0)
        case .settings: nil // don't reopen into Settings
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
    }
}
