import SwiftUI

/// The panel's top-level view. Picks which screen to show from `model.screen`,
/// animates between screens, and handles the keyboard.
struct RootView: View {
    @Environment(BriefModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    /// Passed in from AppDelegate so SwiftUI can ask AppKit to close the popover.
    var closePanel: () -> Void

    /// `@FocusState` tracks keyboard focus. The root view takes focus so it receives key presses.
    @FocusState private var hasKeyboardFocus: Bool

    var body: some View {
        ZStack {
            screen
                // A new `id` tells SwiftUI this is a *different* view, so it runs the transition.
                .id(showsNotReady ? nil : model.screen)
                .transition(screenTransition)
        }
        .environment(\.panelHasRootFocus, hasKeyboardFocus)
        // Every view below picks its accent (the topic's colour / lavender at night) from these.
        .environment(\.edition, model.edition)
        .environment(\.skimTopic, model.topic)
        .animation(.easeInOut(duration: 0.25), value: model.topic)
        // Size to the content: fixed width, natural height, capped at 760pt (less on small
        // screens). The popover follows this size because AppDelegate uses `.preferredContentSize`.
        .frame(width: Theme.panelSize.width)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxHeight: model.maxPanelHeight, alignment: .top)
        .clipped()
        .background(model.edition.backgroundTint) // over the popover's own dark material
        .preferredColorScheme(.dark)
        .animation(screenAnimation, value: model.screen)
        .animation(screenAnimation, value: showsNotReady)
        .animation(.easeInOut(duration: 0.4), value: model.edition)
        // Keyboard handling
        .focusable()
        .focusEffectDisabled() // no blue ring around the whole panel
        .focused($hasKeyboardFocus)
        .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow, .return, .space, .escape]) { press in
            handleKey(press.key)
        }
        .onAppear { hasKeyboardFocus = true }
        // AppDelegate bumps `panelOpenCount` each time the popover opens; grab focus again.
        .onChange(of: model.panelOpenCount) { hasKeyboardFocus = true }
    }

    /// `@ViewBuilder` lets a property return different view types from a `switch`.
    @ViewBuilder
    private var screen: some View {
        if showsNotReady {
            NotReadyView()
        } else {
            switch model.screen {
            case .overview:
                if model.isNight { NightView() } else { OverviewView() }
            case .story(let index) where model.stories.indices.contains(index):
                StoryView(index: index)
            case .story:
                OverviewView() // the brief changed under us; fall back safely
            case .word:
                WordView()
            case .done:
                DoneView()
            case .settings:
                SettingsView()
            }
        }
    }

    private var showsNotReady: Bool {
        // At night we show Night Skim from the cached brief instead of "Not ready yet".
        model.isWaitingForToday && !model.isNight && model.screen != .settings
    }

    // MARK: - Animation

    /// Quick slide + fade; with Reduce Motion turned on, fade only.
    private var screenTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let distance: CGFloat = model.isNavigatingBack ? -36 : 36
        return .asymmetric(
            insertion: .offset(x: distance).combined(with: .opacity),
            removal: .offset(x: -distance).combined(with: .opacity)
        )
    }

    private var screenAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.25, bounce: 0)
    }

    // MARK: - Keyboard

    private func handleKey(_ key: KeyEquivalent) -> KeyPress.Result {
        if key == .escape {
            closePanel()
            return .handled
        }
        if showsNotReady {
            guard key == .return else { return .ignored }
            model.readPreviousBrief()
            return .handled
        }
        switch model.screen {
        case .settings:
            return .ignored
        case .overview:
            switch key {
            case .upArrow: model.moveSelection(by: -1)
            case .downArrow: model.moveSelection(by: 1)
            case .return:
                let choices = model.isNight ? model.nightStoryIndices : Array(model.stories.indices)
                model.open(choices.contains(model.selectedIndex) ? model.selectedIndex : (choices.first ?? 0))
            default: return .ignored
            }
        case .story(let index):
            switch key {
            case .leftArrow: model.previous()
            case .rightArrow: model.next()
            case .space:
                withAnimation(.easeInOut(duration: 0.15)) { model.preferSimple.toggle() }
            case .return:
                if model.stories.indices.contains(index), let url = URL(string: model.stories[index].url) {
                    openURL(url)
                }
            default: return .ignored
            }
        case .word:
            switch key {
            case .return: model.openTermStory()
            case .leftArrow: model.backToOverview()
            default: return .ignored
            }
        case .done:
            guard key == .return else { return .ignored }
            model.reviewStories()
        }
        return .handled
    }
}

#Preview {
    RootView(closePanel: {})
        .environment(BriefModel())
}
