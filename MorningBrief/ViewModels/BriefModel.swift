import Foundation
import Observation

/// The screens the panel can show.
enum Screen: Hashable {
    case overview
    case story(Int)
    case done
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
        didSet { SharedStore.saveProgress(progress) }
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

    init() {
        progress = SharedStore.loadProgress()
        restorePosition()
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

    /// True when every other story is read, so the button should say "Finish".
    func isLastUnread(_ index: Int) -> Bool {
        stories.indices.allSatisfy { $0 == index || isRead(stories[$0]) }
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
        markRead(index)
        if let nextIndex = nextUnread(after: index) {
            go(to: .story(nextIndex))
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

    func moveSelection(by delta: Int) {
        guard !stories.isEmpty else { return }
        if isKeyboardSelecting {
            selectedIndex = min(max(selectedIndex + delta, 0), stories.count - 1)
        }
        isKeyboardSelecting = true // the first press just shows the highlight
    }

    func panelDidOpen() {
        panelOpenCount += 1
    }

    func panelDidClose() {
        isKeyboardSelecting = false
    }

    // MARK: - Private helpers

    private func go(to newScreen: Screen, back: Bool = false) {
        isNavigatingBack = back
        screen = newScreen
        savePosition()
    }

    // MARK: - Resume where you left off

    private func savePosition() {
        let resume: ProgressState.Resume = switch screen {
        case .overview: .init(briefID: brief.id, screen: "overview", storyIndex: selectedIndex)
        case .story(let index): .init(briefID: brief.id, screen: "story", storyIndex: index)
        case .done: .init(briefID: brief.id, screen: "done", storyIndex: 0)
        }
        progress.resume = resume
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

    private func markRead(_ index: Int) {
        guard stories.indices.contains(index) else { return }
        progress.markRead(stories[index], in: brief)
    }

    /// Looks after `index` first, then wraps around to the start, skipping read stories.
    private func nextUnread(after index: Int) -> Int? {
        let order = Array(stories.indices.dropFirst(index + 1)) + Array(stories.indices.prefix(index))
        return order.first { !isRead(stories[$0]) }
    }
}
