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

    var body: some View {
        if #available(macOS 15.0, *) {
            marked.textRenderer(HighlighterRenderer(color: edition.accent.opacity(edition.highlightOpacity)))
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
        phrase.backgroundColor = edition.accent.opacity(edition.highlightOpacity * 0.7)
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

/// Five small dashes: accent for read stories, faint white for unread.
struct ProgressDashes: View {
    let read: Int
    let total: Int
    @Environment(\.edition) private var edition

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<max(total, 0), id: \.self) { index in
                RoundedRectangle(cornerRadius: 3)
                    .fill(index < read ? edition.accent : Theme.dashUnread)
                    .frame(width: 14, height: 5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(read) of \(total) stories read")
    }
}

/// The "☀ Morning Brief" / "☾ Night Brief" label used in the widget and popover headers.
struct EditionLabel: View {
    @Environment(\.edition) private var edition

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: edition.symbol)
                .foregroundStyle(edition.accent)
                .accessibilityHidden(true)
            Text(edition.name)
                .foregroundStyle(Theme.headerLabel)
        }
        .font(.system(size: 15, weight: .medium))
    }
}
