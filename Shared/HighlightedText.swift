import AppKit
import SwiftUI

/// Text with a highlighter mark behind one key phrase, like a marker pen on paper.
///
/// The phrase is drawn in the primary colour with an accent-coloured band behind the bottom ~48%
/// of the letters. Because the band is drawn per line by a `TextRenderer`, it wraps correctly when
/// the phrase breaks across lines. If `highlight` isn't found in `text`, nothing is marked.
struct HighlightedText: View {
    let text: String
    let highlight: String?
    /// Optional styled text in front, e.g. the "THE NEURON — " dateline in the story view.
    var prefix: AttributedString?
    var baseColor: Color = Theme.textBody

    @Environment(\.edition) private var edition
    @Environment(\.accent) private var accent

    var body: some View {
        if #available(macOS 15.0, *) {
            marked.textRenderer(HighlighterRenderer(color: accent.opacity(edition.highlightOpacity)))
        } else {
            Text(fallback) // macOS 14: a full-height background instead of a marker band
        }
    }

    /// Splits the text into before / phrase / after.
    private var parts: (before: String, phrase: String, after: String)? {
        guard let highlight, !highlight.isEmpty, let range = text.range(of: highlight) else { return nil }
        return (String(text[..<range.lowerBound]), String(text[range]), String(text[range.upperBound...]))
    }

    @available(macOS 15.0, *)
    private var marked: Text {
        let lead = Text(prefix ?? AttributedString())
        guard let parts else {
            return Text("\(lead)\(Text(text).foregroundStyle(baseColor))")
        }
        // Text interpolation joins styled pieces into one Text that wraps as a single paragraph.
        return Text("""
        \(lead)\(Text(parts.before).foregroundStyle(baseColor))\
        \(Text(parts.phrase).foregroundStyle(Theme.textPrimary).customAttribute(HighlightMark()))\
        \(Text(parts.after).foregroundStyle(baseColor))
        """)
    }

    private var fallback: AttributedString {
        var result = prefix ?? AttributedString()
        guard let parts else {
            var plain = AttributedString(text)
            plain.foregroundColor = baseColor
            return result + plain
        }
        var before = AttributedString(parts.before)
        before.foregroundColor = baseColor
        var phrase = AttributedString(parts.phrase)
        phrase.foregroundColor = Theme.textPrimary
        phrase.backgroundColor = accent.opacity(edition.highlightOpacity * 0.7)
        var after = AttributedString(parts.after)
        after.foregroundColor = baseColor
        result += before + phrase + after
        return result
    }
}

/// Tags the part of a Text that should get the marker.
@available(macOS 15.0, *)
struct HighlightMark: TextAttribute {}

/// Draws the marker bands first, then the text on top.
@available(macOS 15.0, *)
struct HighlighterRenderer: TextRenderer {
    let color: Color

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line where run[HighlightMark.self] != nil {
                let bounds = run.typographicBounds.rect
                let height = bounds.height * 0.48
                let band = CGRect(x: bounds.minX - 1, y: bounds.maxY - height,
                                  width: bounds.width + 2, height: height)
                context.fill(Path(roundedRect: band, cornerRadius: 2), with: .color(color))
            }
        }
        for line in layout {
            context.draw(line)
        }
    }
}

/// Five small dashes, one per story in reading order: accent if that story is read, faint white
/// if not. Lit by position, so reading only story 3 lights the third dash, not the first.
struct ProgressDashes: View {
    /// One flag per story, in brief order.
    let readFlags: [Bool]
    /// Popover 14×5; the widget uses 9×3.
    var dashWidth: CGFloat = 14
    var dashHeight: CGFloat = 5
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: dashHeight < 4 ? 2 : 3) {
            ForEach(readFlags.indices, id: \.self) { index in
                RoundedRectangle(cornerRadius: min(3, dashHeight / 2))
                    .fill(readFlags[index] ? accent : Theme.dashUnread)
                    .frame(width: dashWidth, height: dashHeight)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(readFlags.filter { $0 }.count) of \(readFlags.count) stories read")
    }
}

/// The "☀ Morning Skim" / "☾ Night Skim" label used in the widget and popover headers.
struct EditionLabel: View {
    @Environment(\.edition) private var edition
    @Environment(\.accent) private var accent
    /// Popover 15/15; the widget uses 11pt text with a 12pt icon.
    var textSize: CGFloat = 15
    var iconSize: CGFloat = 15

    var body: some View {
        HStack(spacing: textSize < 13 ? 4 : 6) {
            Image(systemName: edition.symbol)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            // Popover only: the label takes the accent (topic colour by day, lavender at night).
            Text(edition.name)
                .font(.system(size: textSize, weight: .medium))
                .foregroundStyle(accent)
        }
    }
}

/// Text with a highlight that fits in `lines` lines and NEVER cuts the highlighted phrase.
///
/// It tries three versions and shows the first one that fits:
/// 1. the whole text with the highlight;
/// 2. the text up to the end of the highlight, then "…" (the words after it are dropped);
/// 3. the text without any highlight, truncated normally.
struct FittedHighlightText: View {
    let text: String
    let highlight: String?
    let size: CGFloat
    let lines: Int

    var body: some View {
        FirstThatFits(maxHeight: maxHeight) {
            HighlightedText(text: text, highlight: highlight)
            if let cutAfterHighlight {
                HighlightedText(text: cutAfterHighlight, highlight: highlight)
            }
            Text(text)
                .foregroundStyle(Theme.textBody)
                .lineLimit(lines)
        }
        .font(.system(size: size))
        // VoiceOver always reads the full sentence, whichever version is on screen.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }

    /// "…about one-fifth as many searches as Google…" — only if there are words after it.
    private var cutAfterHighlight: String? {
        guard let highlight, !highlight.isEmpty, let range = text.range(of: highlight),
              !text[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).isEmpty
        else { return nil }
        return String(text[..<range.upperBound]) + "…"
    }

    /// The height of `lines` lines of system text at this size (plus a little slack, less than a line).
    private var maxHeight: CGFloat {
        let font = NSFont.systemFont(ofSize: size)
        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        return lineHeight * CGFloat(lines) + lineHeight * 0.4
    }
}

/// A tiny custom layout: measures each child at the offered width and shows the first child
/// whose height fits `maxHeight` (the last child is the fallback). The others are moved far
/// off-screen, where the widget clips them away.
struct FirstThatFits: Layout {
    var maxHeight: CGFloat

    private func chosen(width: CGFloat?, _ subviews: Subviews) -> Int {
        for index in subviews.indices.dropLast() {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            if size.height <= maxHeight { return index }
        }
        return subviews.count - 1
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let index = chosen(width: proposal.width, subviews)
        let size = subviews[index].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let index = chosen(width: bounds.width, subviews)
        let childProposal = ProposedViewSize(width: bounds.width, height: nil)
        for other in subviews.indices {
            let origin = other == index ? bounds.origin : CGPoint(x: bounds.minX - 100_000, y: bounds.minY)
            subviews[other].place(at: origin, proposal: childProposal)
        }
    }
}
