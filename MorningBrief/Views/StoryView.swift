import SwiftUI

/// One story: headline, source, and either the summary or the simple explanation.
struct StoryView: View {
    @Environment(BriefModel.self) private var model
    /// Opens a URL in the default browser.
    @Environment(\.openURL) private var openURL
    let index: Int

    private var story: Story { model.stories[index] }

    var body: some View {
        // `@Bindable` lets us make a two-way binding ($model.preferSimple) into an @Observable model.
        @Bindable var model = model

        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, Theme.pagePadding - 8)

            SegmentedSwitch(isSecondSelected: $model.preferSimple, first: "Summary", second: "Explain it simply")
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, 16)

            ScrollView {
                StoryCard(story: story, showSimple: model.preferSimple) { openOriginal() }
                    .padding(.horizontal, Theme.pagePadding)
            }
            .scrollIndicators(.never)

            bottomButtons
                .padding(.horizontal, Theme.pagePadding)
                .padding(.vertical, 16)

            KeyHintsFooter(hints: ["← → stories", "space simpler", "↵ original"])
        }
    }

    private var topBar: some View {
        HStack {
            Button { model.backToOverview() } label: {
                Label("All stories", systemImage: "chevron.left")
                    .labelStyle(.titleAndIcon)
                    .padding(.horizontal, 8)
            }
            .buttonStyle(TextButtonStyle())

            Spacer()

            Text("\(index + 1) of \(model.stories.count)")
                .font(.callout.monospacedDigit())
                .foregroundStyle(Theme.textTertiary)
                .padding(.horizontal, 8)
        }
        .padding(.vertical, 6)
    }

    private var bottomButtons: some View {
        HStack(spacing: 10) {
            Button { model.previous() } label: {
                Image(systemName: "arrow.left")
            }
            .buttonStyle(IconButtonStyle())
            .disabled(index == 0)
            .opacity(index == 0 ? 0.4 : 1)
            .accessibilityLabel("Previous story")

            Button(model.isLastUnread(index) ? "Finish" : "Next story") { model.next() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    func openOriginal() {
        if let url = URL(string: story.url) { openURL(url) }
    }
}

/// The card with the story's text. Separate view so it can be previewed and reused.
struct StoryCard: View {
    let story: Story
    let showSimple: Bool
    var openOriginal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 6) {
                Pill.topic(story.topic)
                if story.isBig { Pill.bigStory }
            }

            Text(story.title)
                .font(Theme.serif(27))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            sourceLine

            Text(AttributedString.brief(showSimple ? story.simple : story.summary))
                .font(.body)
                .lineSpacing(5)
                .foregroundStyle(Theme.textBody)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                // Re-render with a fade when switching Summary ↔ Simple.
                .id(showSimple)
                .transition(.opacity)

            Button(action: openOriginal) {
                Text("Read original on \(story.source) ↗")
            }
            .buttonStyle(TextButtonStyle(color: Theme.link))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.cardBorder))
    }

    private var sourceLine: some View {
        HStack(spacing: 8) {
            Text(String(story.source.prefix(1)))
                .font(.caption2.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 20, height: 20)
                .background(Theme.secondaryBorder, in: Circle())
                .accessibilityHidden(true)
            Text(story.source)
                .font(.callout.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
            Text("·").foregroundStyle(Theme.textTertiary)
            Text(story.date)
                .font(.callout)
                .foregroundStyle(Theme.textTertiary)
        }
    }
}

#Preview {
    StoryView(index: 4)
        .environment(BriefModel())
        .frame(width: 420, height: 760)
        .background(Theme.background)
}
