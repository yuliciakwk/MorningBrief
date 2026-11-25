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

            // Scrolls only if long headlines don't fit; otherwise it sits still.
            ScrollView {
                storyList
                    .padding(.horizontal, 12)
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .padding(.bottom, 12)

            primaryButton
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, 16)

            KeyHintsFooter(hints: ["↑↓ choose", "↵ open", "esc close", "⌥⌘B anywhere"])
        }
    }

    // MARK: - Pieces
    // Splitting `body` into computed properties keeps each piece short and readable.

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Morning Brief")
                    .font(Theme.serif(28))
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Button { model.openSettings() } label: {
                Image(systemName: "gearshape")
                    .font(.body)
                    .frame(width: Theme.minTapSize, height: Theme.minTapSize)
            }
            .buttonStyle(TextButtonStyle(color: Theme.textTertiary))
            .accessibilityLabel("Settings")
            .help("Settings")
            ProgressRing(done: model.readCount, total: model.stories.count)
        }
    }

    /// "Couldn't update · Retry", "Updating…", or a note about headlines-only/sample mode.
    @ViewBuilder
    private var banner: some View {
        Group {
            if case .failed = model.loadState {
                StatusBanner(message: "Couldn't update", actionTitle: "Retry") { model.refresh() }
            } else if model.loadState == .loading {
                StatusBanner(message: "Updating today's brief…")
            } else if model.brief.kind == .headlines {
                StatusBanner(message: model.hasAPIKey ? "Summaries unavailable, showing headlines" : "Add an API key for summaries",
                             actionTitle: model.hasAPIKey ? "Retry" : "Settings") {
                    model.hasAPIKey ? model.refresh() : model.openSettings()
                }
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
                HStack(spacing: 8) {
                    Text(story.topic.label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isRead ? Theme.textTertiary : story.topic.tint)
                    if story.isBig {
                        Text("Big story")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isRead ? Theme.textTertiary : Theme.bigStoryText)
                    }
                }
                Text(story.title)
                    .font(Theme.serif(17))
                    .foregroundStyle(isRead ? Theme.textTertiary : Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if isRead {
                Image(systemName: "checkmark")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 2)
                    .accessibilityLabel("Read")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: Theme.minTapSize, alignment: .leading)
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
