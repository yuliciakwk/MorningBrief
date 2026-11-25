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

            Button(model.isLastStory(index) ? "Finish" : "Next story") { model.next() }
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
                .font(Theme.headline(27)) // the one bold thing on this screen
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            // The key fact gets the highlighter (it comes from the summary, so "Simpler" has none).
            HighlightedText(
                text: showSimple ? story.plainSimple : story.plainSummary,
                highlight: showSimple ? nil : story.highlight,
                prefix: dateline
            )
                .font(.body)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                // No .textSelection here: selectable text skips the custom renderer that draws the marker.
                .id(showSimple) // fade between Summary and Simpler
                .transition(.opacity)

            if let url = URL(string: story.url) {
                TextLink(title: "Read original on \(story.source) ↗", url: url)
            }
        }
    }

    /// "AI · NOV 18 · BIG STORY" in small grey capitals.
    private var kicker: some View {
        // "Today" / "Yesterday" / "Nov 18", relative to when the brief was made.
        let date = model.brief.dateLabel(for: story)
        return Text((story.isBig ? "\(story.topic.label) · \(date) · Big story" : "\(story.topic.label) · \(date)").uppercased())
            .font(.caption2.weight(.medium))
            .tracking(0.6)
            .foregroundStyle(Theme.textSecondary)
    }

    /// "THE NEURON — " in small caps before the paragraph. Medium weight, not bold: the headline
    /// is the only bold text on the screen.
    private var dateline: AttributedString {
        // Small caps need lowercase letters: the font then draws them as small capitals.
        var source = AttributedString(story.source.lowercased())
        source.font = .body.weight(.semibold).lowercaseSmallCaps()
        source.foregroundColor = Theme.textPrimary
        var dash = AttributedString(" — ")
        dash.foregroundColor = Theme.textSecondary
        return source + dash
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
