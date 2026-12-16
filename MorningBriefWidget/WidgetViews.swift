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

/// "☀ Skim · Finance" on the left (the topic in its accent), five progress dashes on the right.
struct WidgetHeader: View {
    let entry: BriefEntry

    var body: some View {
        HStack {
            WidgetTopicLabel(topic: entry.topic)
            Spacer(minLength: 8)
            // Yesterday's progress would be misleading while waiting for today's Skim, and a topic
            // that's switched off has nothing to show.
            if entry.isTopicEnabled, !entry.isWaitingForToday {
                ProgressDashes(readFlags: entry.stories.map { entry.readIDs.contains($0.id) }, dashWidth: 9, dashHeight: 3)
            }
        }
    }
}

/// "☀ Skim · Tech" by day, "☾ Night Skim · Tech" after 7 PM, 11pt medium with a 12pt icon.
/// Only the icon and the topic name use the accent.
struct WidgetTopicLabel: View {
    @Environment(\.edition) private var edition
    @Environment(\.accent) private var accent
    let topic: SkimTopic

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: edition.symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text("\(Text(edition == .night ? "Night Skim · " : "Skim · ").foregroundStyle(Theme.headerLabel))\(Text(topic.name).foregroundStyle(accent))")
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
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
                Link(destination: lead.deepLink(topic: entry.topic)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.leadLabel)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.textSecondary)
                        Text(lead.title)
                            .headlineFont(19)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                        FittedHighlightText(text: lead.widgetText, highlight: lead.highlight, size: 13, lines: 3)
                    }
                    .leadingText()
                }
            }

            if let term = entry.brief?.term {
                WidgetWord(term: term, topic: entry.topic)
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
                Link(destination: lead.deepLink(topic: entry.topic)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lead.title)
                            .headlineFont(15)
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

/// Small: just the word. No header. Tapping opens the Word card.
struct SmallBriefView: View {
    @Environment(\.edition) private var edition
    @Environment(\.accent) private var accent
    let entry: BriefEntry

    var body: some View {
        Group {
            if let term = entry.brief?.term {
                VStack(alignment: .leading, spacing: 4) {
                    Text(edition.wordLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(accent)
                    Text(term.word)
                        .headlineFont(17)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                    Text(term.definition)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(3)
                    Spacer(minLength: 0)
                }
                .widgetURL(Term.deepLink(topic: entry.topic)) // the term opens the Word card
            } else if let lead = entry.lead {
                // No word (e.g. a headlines-only day): show the lead headline instead.
                VStack(alignment: .leading, spacing: 4) {
                    Text(lead.category)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textSecondary)
                    Text(lead.title)
                        .headlineFont(17)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(4)
                    Spacer(minLength: 0)
                }
                .widgetURL(lead.deepLink(topic: entry.topic))
            }
        }
        .leadingText()
    }
}

/// "New word" / "This morning's word", the term and its definition (large widget).
struct WidgetWord: View {
    @Environment(\.edition) private var edition
    @Environment(\.accent) private var accent
    let term: Term
    let topic: SkimTopic

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 2) {
            Text(edition.wordLabel)
                .font(.system(size: 10))
                .foregroundStyle(accent)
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
        Link(destination: Term.deepLink(topic: topic)) { content } // opens the Word card
    }
}

/// After one hairline: "Next up · …" / "Then · …" in the morning,
/// "Still unread · …" / "Tomorrow · New Skim at 7:00 AM" at night ("Today" after midnight).
struct BottomLines: View {
    let entry: BriefEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 0.5)
                .padding(.bottom, 3)

            if entry.edition == .morning {
                if let next = entry.otherUnread.first { line("Next up", next.title, link: next.deepLink(topic: entry.topic)) }
                if entry.otherUnread.count > 1 {
                    let then = entry.otherUnread[1]
                    line("Then", then.title, link: then.deepLink(topic: entry.topic))
                }
                if entry.otherUnread.isEmpty { line(arrivalDay, "New Skim at \(arrivalTime)", link: nil) }
            } else {
                if let still = entry.otherUnread.first { line("Still unread", still.title, link: still.deepLink(topic: entry.topic)) }
                line(arrivalDay, "New Skim at \(arrivalTime)", link: nil)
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

    private var arrivalTime: String { Edition.arrivalTime(on: entry.date) }
    private var arrivalDay: String { Edition.arrivalDay(on: entry.date) }
}

/// "You're all caught up" / "Your first Skim is on its way": the header (except on small, which
/// has none), one headline and one quiet line, in the same fonts and colours as a story.
struct MessageView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BriefEntry
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if family != .systemSmall {
                WidgetHeader(entry: entry)
                    .padding(.bottom, Size.sectionGap)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .headlineFont(family == .systemLarge ? 19 : family == .systemMedium ? 15 : 17)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(3)
                Text(detail)
                    .font(.system(size: family == .systemLarge ? 13 : 12))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(3)
            }
            .leadingText()
            Spacer(minLength: 0)
        }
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
