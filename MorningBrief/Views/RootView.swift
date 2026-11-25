import SwiftUI

/// The panel's top-level view. Picks which screen to show.
struct RootView: View {
    /// Passed in from AppDelegate so SwiftUI can ask AppKit to close the popover.
    var closePanel: () -> Void

    var body: some View {
        OverviewView()
            .frame(width: Theme.panelSize.width, height: Theme.panelSize.height)
            .background(Theme.background)
            .preferredColorScheme(.dark)
    }
}

#Preview {
    RootView(closePanel: {})
        .environment(BriefModel())
}
