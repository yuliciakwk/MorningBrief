import AppKit
import SwiftUI

/// One story: headline, then a dateline-style paragraph, then the buttons right below it.
struct StoryView: View {
    @Environment(BriefModel.self) private var model
    let index: Int

    private var story: Story { model.stories[index] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar
                .padding(.horizontal, Theme.pagePadding - 8)

            StoryText(story: story, showSimple: model.preferSimple)
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, 8)

            bottomButtons
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, 24)
                .padding(.bottom, 20)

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
}

/// The story itself, laid out like a newspaper item (no card around it).
struct StoryText: View {
    @Environment(BriefModel.self) private var model
    let story: Story
    let showSimple: Bool

    var body: some View {
        // `@Bindable` lets us make a two-way binding ($model.preferSimple) into an @Observable model.
        @Bindable var model = model

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                kicker
                Spacer()
                // A small native segmented control; macOS draws and animates it for us.
                Picker("Text style", selection: $model.preferSimple) {
                    Text("Summary").tag(false)
                    Text("Simpler").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .fixedSize()
                .focusEffectDisabled()
            }

            Text(story.title)
                .font(Theme.serif(27))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(paragraph)
                .font(.body)
                .lineSpacing(5)
                .foregroundStyle(Theme.textBody)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .id(showSimple) // fade between Summary and Simpler
                .transition(.opacity)

            if let url = URL(string: story.url) {
                TextLink(title: "Read original on \(story.source) ↗", url: url)
            }
        }
    }

    /// "AI · NOV 18" in small grey capitals, with "BIG STORY" in amber when it applies.
    private var kicker: some View {
        HStack(spacing: 6) {
            Text("\(story.topic.label) · \(story.date)".uppercased())
                .foregroundStyle(Theme.textTertiary)
            if story.isBig {
                Text("· BIG STORY").foregroundStyle(Theme.bigStoryText)
            }
        }
        .font(.caption2.weight(.semibold))
        .tracking(0.6)
    }

    /// "THE NEURON — OpenAI released **two new models**…" as one styled paragraph.
    private var paragraph: AttributedString {
        // Small caps need lowercase letters: the font then draws them as small capitals.
        var dateline = AttributedString(story.source.lowercased())
        dateline.font = .body.weight(.bold).lowercaseSmallCaps()
        dateline.foregroundColor = Theme.textPrimary
        var dash = AttributedString(" — ")
        dash.foregroundColor = Theme.textTertiary
        return dateline + dash + AttributedString.brief(showSimple ? story.simple : story.summary)
    }
}

/// A plain text link: link colour, underline on hover, pointing-hand cursor. No border or background.
struct TextLink: View {
    let title: String
    let url: URL
    @Environment(\.openURL) private var openURL
    @State private var isHovered = false

    var body: some View {
        Text(title)
            .font(.callout)
            .foregroundStyle(Theme.link)
            .underline(isHovered)
            .onHover { hovering in
                isHovered = hovering
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
            .onTapGesture { openURL(url) }
            // Put the normal cursor back if the screen changes while the mouse is over the link.
            .onDisappear { if isHovered { NSCursor.pop(); isHovered = false } }
            .accessibilityAddTraits(.isLink)
            .accessibilityAction { openURL(url) }
    }
}

#Preview {
    StoryView(index: 4)
        .environment(BriefModel())
        .frame(width: 420)
        .background(Theme.background)
}
