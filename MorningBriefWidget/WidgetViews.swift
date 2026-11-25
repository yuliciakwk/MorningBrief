import SwiftUI
import WidgetKit

// Layout rules (SPEC.md): one focal point per size, and only that text is bold.
// The accent colour appears only in the icon, the highlighter, the word label and the dashes.

/// "☀ Morning Brief" on the left, five progress dashes on the right.
struct WidgetHeader: View {
    let entry: BriefEntry

    var body: some View {
        HStack {
            EditionLabel()
            Spacer(minLength: 8)
            ProgressDashes(read: entry.readCount, total: entry.brief.stories.count)
        }
    }
}

/// Large: label, lead headline, summary with highlight, the word, then two lines at the bottom.
struct LargeBriefView: View {
    let entry: BriefEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(entry: entry)
                .padding(.bottom, 14)

            if let lead = entry.lead {
                Link(destination: lead.deepLink) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(entry.leadLabel)
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.textSecondary)
                        Text(lead.title)
                            .font(Theme.headline(29))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                        HighlightedText(text: lead.widgetText, highlight: lead.highlight)
                            .font(.system(size: 17))
                            .lineLimit(3)
                    }
                    .leadingText()
                }
            }

            Spacer(minLength: 12)

            if let term = entry.brief.term {
                WidgetWord(term: term, story: entry.brief.termStory, termSize: 17, definitionLines: 2)
            }

            Spacer(minLength: 12)

            BottomLines(entry: entry)
        }
    }
}

/// Medium: header, lead headline and one sentence with the highlight.
struct MediumBriefView: View {
    let entry: BriefEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(entry: entry)
            Spacer(minLength: 6)
            if let lead = entry.lead {
                Link(destination: lead.deepLink) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lead.title)
                            .font(Theme.headline(24))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                        HighlightedText(text: lead.oneSentence, highlight: lead.highlight)
                            .font(.system(size: 17))
                            .lineLimit(2)
                            .minimumScaleFactor(0.9)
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
                        .font(.system(size: 13))
                        .foregroundStyle(edition.accent)
                    Text(term.word)
                        .font(Theme.headline(25))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(3)
                        .minimumScaleFactor(0.7)
                    Text(term.definition)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(3)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                }
                .widgetURL(entry.brief.termStory?.deepLink)
            } else if let lead = entry.lead {
                // No word (e.g. headlines-only day): show the lead headline instead.
                VStack(alignment: .leading, spacing: 4) {
                    Text(lead.topic.label)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                    Text(lead.title)
                        .font(Theme.headline(20))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(4)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                }
                .widgetURL(lead.deepLink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "New word" / "This morning's word", the term and its definition.
struct WidgetWord: View {
    @Environment(\.edition) private var edition
    let term: Term
    let story: Story?
    let termSize: CGFloat
    let definitionLines: Int

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 2) {
            Text(edition.wordLabel)
                .font(.system(size: 13))
                .foregroundStyle(edition.accent)
            Text(term.word)
                .font(.system(size: termSize, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            Text(term.definition)
                .font(.system(size: 15))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(definitionLines)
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
        VStack(alignment: .leading, spacing: 6) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 0.5)
                .padding(.bottom, 4)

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
            .font(.system(size: 15))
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
