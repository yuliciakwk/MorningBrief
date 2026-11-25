import SwiftUI

/// The panel's top-level view. Picks which screen to show from `model.screen`.
struct RootView: View {
    @Environment(BriefModel.self) private var model
    /// Passed in from AppDelegate so SwiftUI can ask AppKit to close the popover.
    var closePanel: () -> Void

    var body: some View {
        screen
            .frame(width: Theme.panelSize.width, height: Theme.panelSize.height)
            .background(Theme.background)
            .preferredColorScheme(.dark)
    }

    /// `@ViewBuilder` lets a function return different view types from a `switch`.
    @ViewBuilder
    private var screen: some View {
        switch model.screen {
        case .overview:
            OverviewView()
        case .story(let index):
            StoryView(index: index)
        case .done:
            DoneView()
        }
    }
}

#Preview {
    RootView(closePanel: {})
        .environment(BriefModel())
}
