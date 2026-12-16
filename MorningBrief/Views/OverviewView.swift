import SwiftUI

/// The first screen: today's five headlines and a button to start reading.
struct OverviewView: View {
    // Reads the shared model that AppDelegate put into the environment.
    @Environment(BriefModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, Theme.pagePadding)
                .padding(.bottom, 16)

            banner
                .padding(.horizontal, Theme.pagePadding)

            storyList
                .padding(.horizontal, 12)
                .padding(.bottom, 8)

            if let term = model.brief.term {
                WordSection(term: term) { model.openWord() }
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.bottom, 20)
            }

            primaryButton
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, 16)

            KeyHintsFooter(hints: ["↑↓ choose", "↵ open", "esc close", "⌥⌘B anywhere"])
        }
    }

    // MARK: - Pieces
    // Splitting `body` into computed properties keeps each piece short and readable.

    private var header: some View {
        PanelHeader(subtitle: subtitle)
    }

    /// "Couldn't update · Retry", "Updating…", a note about headlines-only/sample mode,
    /// or "Menu bar icon is hidden · Show it".
    @ViewBuilder
    private var banner: some View {
        Group {
            if case .failed = model.loadState {
                StatusBanner(message: "Couldn't update", actionTitle: "Retry") { model.refresh() }
            } else if model.loadState == .loading {
                StatusBanner(message: "Updating today's Skim…")
            } else if model.brief.kind == .headlines {
                StatusBanner(message: !model.hasAPIKey ? "Add an API key for summaries"
                                : model.summaryError.map { "Summaries failed: \($0)" } ?? "Summaries unavailable, showing headlines",
                             actionTitle: model.hasAPIKey ? "Retry" : "Settings") {
                    model.hasAPIKey ? model.refresh([model.topic]) : model.openSettings()
                }
            } else if model.isMenuBarIconHidden {
                StatusBanner(message: "Menu bar icon is hidden", actionTitle: "Show it") { model.openMenuBarSettings() }
            }
        }
        .padding(.bottom, 12)
    }

    private var subtitle: String {
        let date = DayKey.date(from: model.brief.day) ?? Date()
        let day = date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        return "\(day) · \(model.stories.count) stories · about \(model.brief.readingMinutes) min"
    }


    private var storyList: some View {
        VStack(spacing: 2) {
            // `Array(...enumerated())` gives us each story with its position.
            ForEach(Array(model.stories.enumerated()), id: \.element.id) { index, story in
                Button { model.open(index) } label: {
                    StoryRow(story: story, isRead: model.isRead(story))
                }
                .buttonStyle(RowButtonStyle(isSelected: model.isKeyboardSelecting && index == model.selectedIndex))
            }
        }
    }

    private var primaryButton: some View {
        Button(primaryTitle) { model.startOrContinue() }
            .buttonStyle(PrimaryButtonStyle())
    }

    private var primaryTitle: String {
        if let next = model.firstUnreadIndex {
            return model.readCount == 0 ? "Start reading" : "Continue with story \(next + 1)"
        }
        return "See today's progress"
    }
}

/// One headline in the Overview list.
struct StoryRow: View {
    let story: Story
    let isRead: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                // Topic in plain grey: no coloured labels (SPEC.md).
                Text(story.isBig ? "\(story.category) · Big story" : story.category)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                Text(story.title)
                    .headlineFont(17, weight: .medium)
                    .foregroundStyle(isRead ? Theme.textSecondary : Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if isRead {
                Image(systemName: "checkmark")
                    .font(.callout)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.top, 2)
                    .accessibilityLabel("Read")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: Theme.minTapSize, alignment: .leading)
    }
}

/// The topic switcher (when more than one topic is on), then "☀ Morning Skim · · · · ·  ⚙︎"
/// with a grey subtitle underneath. Shared by morning and night.
struct PanelHeader: View {
    @Environment(BriefModel.self) private var model
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.enabledTopics.count > 1 {
                TopicSwitcher()
                    .padding(.bottom, 6)
            }
            HStack(alignment: .center, spacing: 12) {
                EditionLabel()
                Spacer()
                ProgressDashes(readFlags: model.stories.map(model.isRead))
                Button { model.openSettings() } label: {
                    Image(systemName: "gearshape")
                        .font(.body)
                        .frame(width: 32, height: Theme.minTapSize)
                }
                .buttonStyle(TextButtonStyle(color: Theme.textSecondary))
                .accessibilityLabel("Settings")
                .help("Settings")
            }
            Text(subtitle)
                .font(.callout)
                .foregroundStyle(Theme.textSecondary)
        }
    }
}

/// A small segmented control with the enabled topics only.
struct TopicSwitcher: View {
    @Environment(BriefModel.self) private var model

    var body: some View {
        Picker("Topic", selection: Binding(get: { model.topic }, set: { model.selectTopic($0) })) {
            ForEach(model.enabledTopics) { topic in
                Text(topic.name).tag(topic)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
        .fixedSize()
        .accessibilityLabel("Topic")
    }
}

/// "New word" / "This morning's word", the term and its definition. Tapping opens its story.
struct WordSection: View {
    @Environment(\.edition) private var edition
    @Environment(\.accent) private var accent
    let term: Term
    var open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 3) {
                Text(edition.wordLabel)
                    .font(.system(size: 13))
                    .foregroundStyle(accent)
                Text(term.word)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                Text(term.definition)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityHint("Opens the word card")
    }
}

/// The row of keyboard hints at the bottom of each screen.
struct KeyHintsFooter: View {
    let hints: [String]

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.divider).frame(height: 1)
            Text(hints.joined(separator: "  ·  "))
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
    }
}

#Preview {
    OverviewView()
        .environment(BriefModel())
        .frame(width: 420, height: 760)
        .background(Theme.background)
}
