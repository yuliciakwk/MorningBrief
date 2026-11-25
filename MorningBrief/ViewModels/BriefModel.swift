import Foundation
import Observation

/// The single source of truth for the panel.
///
/// `@Observable` makes SwiftUI watch this class: when a property that a view reads changes,
/// only the views that read it redraw. No `@Published` needed.
@Observable
final class BriefModel {
    var brief: Brief = SampleData.brief()
    var readStoryIDs: Set<String> = []
    /// Which row the keyboard selection is on in the Overview list.
    var selectedIndex = 0

    var stories: [Story] { brief.stories }
    var readCount: Int { stories.filter { readStoryIDs.contains($0.id) }.count }

    func isRead(_ story: Story) -> Bool { readStoryIDs.contains(story.id) }

    /// The first story you haven't read yet, or nil when you've read them all.
    var firstUnreadIndex: Int? { stories.firstIndex { !isRead($0) } }
}
