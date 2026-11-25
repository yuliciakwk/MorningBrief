import SwiftUI

extension AttributedString {
    /// Turns "OpenAI released **two new models**" into styled text where the bold parts are
    /// also brighter, so key facts stand out. Falls back to plain text if the markdown is broken.
    static func brief(_ markdown: String, boldColor: Color = Theme.textPrimary) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        guard var text = try? AttributedString(markdown: markdown, options: options) else {
            return AttributedString(markdown.replacingOccurrences(of: "**", with: ""))
        }
        // `runs` are stretches of text that share the same attributes, e.g. one bold phrase.
        for run in text.runs where run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
            text[run.range].foregroundColor = boldColor
        }
        return text
    }
}
