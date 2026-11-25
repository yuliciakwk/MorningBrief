import SwiftUI
import WidgetKit

// Layout rules (SPEC.md): one focal point per size, and only that text is bold.
// The accent colour appears only in the icon, the highlighter, the word label and the dashes.
// Sizes are the real point sizes from SPEC.md ("Real widget sizes"), not the prototype's.

/// Widget sizes in one place, so the layouts below read like the spec.
private enum Size {
    static let padding: CGFloat = 16
    static let sectionGap: CGFloat = 12   // spec: 10–14pt between sections
}

/// "☀ Morning Brief" on the left, five progress dashes on the right.
struct WidgetHeader: View {
    let entry: BriefEntry

    var body: some View {
        HStack {
            EditionLabel(textSize: 11, iconSize: 12)
            Spacer(minLength: 8)
            ProgressDashes(read: entry.readCount, total: entry.brief.stories.count, dashWidth: 9, dashHeight: 3)
        }
    }
}

/// Large: label, lead headline, summary with highlight, the word, then two lines at the bottom.
struct LargeBriefView: View {
    let entry: BriefEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(entry: entry)
                .padding(.bottom, Size.sectionGap)

            if let lead = entry.lead {
                Link(destination: lead.deepLink) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.leadLabel)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.textSecondary)
                        Text(lead.title)
                            .font(Theme.headline(19))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                        FittedHighlightText(text: lead.widgetText, highlight: lead.highlight, size: 13, lines: 3)
                    }
                    .leadingText()
                }
            }

            if let term = entry.brief.term {
                WidgetWord(term: term, story: entry.brief.termStory)
                    .padding(.top, 14)
            }

            // Leftover space goes here, so "Next up" / "Then" stay pinned to the bottom.
            Spacer(minLength: 10)

            BottomLines(entry: entry)
        }
    }
}

/// Medium: header, lead headline and the one-sentence `widgetShort` with the highlight.
struct MediumBriefView: View {
    let entry: BriefEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(entry: entry)
                .padding(.bottom, Size.sectionGap)
            if let lead = entry.lead {
                Link(destination: lead.deepLink) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lead.title)
                            .font(Theme.headline(15))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                        FittedHighlightText(text: lead.shortText, highlight: lead.highlight, size: 12, lines: 2)
                    }
                    .leadingText()
                }
            }
            Spacer(minLength: 0)
        }
    }
}

/// Small: just the word. No header. Tapping opens the story the word comes from.
struct SmallBriefView: View {
    @Environment(\.edition) private var edition
    let entry: BriefEntry

    var body: some View {
        Group {
            if let term = entry.brief.term {
                VStack(alignment: .leading, spacing: 4) {
                    Text(edition.wordLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(edition.accent)
                    Text(term.word)
                        .font(Theme.headline(17))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                    Text(term.definition)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(3)
                    Spacer(minLength: 0)
                }
                .widgetURL(entry.brief.termStory?.deepLink)
            } else if let lead = entry.lead {
                // No word (e.g. a headlines-only day): show the lead headline instead.
                VStack(alignment: .leading, spacing: 4) {
                    Text(lead.topic.label)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textSecondary)
                    Text(lead.title)
                        .font(Theme.headline(17))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(4)
                    Spacer(minLength: 0)
                }
                .widgetURL(lead.deepLink)
            }
        }
        .leadingText()
    }
}

/// "New word" / "This morning's word", the term and its definition (large widget).
struct WidgetWord: View {
    @Environment(\.edition) private var edition
    let term: Term
    let story: Story?

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 2) {
            Text(edition.wordLabel)
                .font(.system(size: 10))
                .foregroundStyle(edition.accent)
            Text(term.word)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            Text(term.definition)
                .font(.system(size: 11))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(2)
        }
        .leadingText()
        if let story {
            Link(destination: story.deepLink) { content }
        } else {
            content
        }
    }
}

/// After one hairline: "Next up · …" / "Then · …" in the morning,
/// "Still unread · …" / "Tomorrow · New brief at 7:00 AM" at night.
struct BottomLines: View {
    let entry: BriefEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 0.5)
                .padding(.bottom, 3)

            if entry.edition == .morning {
                if let next = entry.otherUnread.first { line("Next up", next.title, link: next.deepLink) }
                if entry.otherUnread.count > 1 {
                    let then = entry.otherUnread[1]
                    line("Then", then.title, link: then.deepLink)
                }
                if entry.otherUnread.isEmpty { line("Tomorrow", "New brief at \(arrivalTime)", link: nil) }
            } else {
                if let still = entry.otherUnread.first { line("Still unread", still.title, link: still.deepLink) }
                line("Tomorrow", "New brief at \(arrivalTime)", link: nil)
            }
        }
    }

    @ViewBuilder
    private func line(_ label: String, _ text: String, link: URL?) -> some View {
        let row = Text("\(Text(label).foregroundStyle(Theme.textSecondary))\(Text(" · \(text)").foregroundStyle(Theme.textBody))")
            .font(.system(size: 11))
            .lineLimit(1)
            .truncationMode(.tail)
            .leadingText()
        if let link { Link(destination: link) { row } } else { row }
    }

    private var arrivalTime: String {
        let date = Calendar.current.date(bySettingHour: Edition.newBriefHour, minute: 0, second: 0, of: entry.date) ?? entry.date
        return date.formatted(date: .omitted, time: .shortened)
    }
}

extension View {
    /// Left-aligns wrapped text and stretches to full width (a `Link` would centre it otherwise).
    func leadingText() -> some View {
        multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The widget's own 16pt padding (system margins are turned off so the spec's value is exact).
extension View {
    func widgetPadding() -> some View { padding(Size.padding) }
}
