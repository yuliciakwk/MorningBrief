import SwiftUI

/// The Word card: today's term (bold), what it means, an example sentence,
/// and a small "From: {headline}" link to the story it came from.
/// Opened by tapping the term in the overview, Night Skim or the widget.
struct WordView: View {
    @Environment(BriefModel.self) private var model
    @Environment(\.edition) private var edition
    @Environment(\.accent) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar
                .padding(.horizontal, Theme.pagePadding - 8)

            if let term = model.brief.term {
                card(term)
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
            }

            KeyHintsFooter(hints: ["↵ open story", "← back", "esc close"])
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
        }
        .padding(.vertical, 6)
    }

    private func card(_ term: Term) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(edition.wordLabel)
                .font(.callout)
                .foregroundStyle(accent)

            Text(term.word)
                .headlineFont(27) // the one bold thing on this screen
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(term.definition)
                .font(.title3)
                .foregroundStyle(Theme.textBody)
                .fixedSize(horizontal: false, vertical: true)

            if let example = term.example {
                Text(example)
                    .font(.body)
                    .italic()
                    .lineSpacing(4)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let story = model.brief.termStory {
                // A quiet secondary link, not a big button: the word is the point of this card.
                Button { model.openTermStory() } label: {
                    Text("From: \(story.title)")
                        .multilineTextAlignment(.leading)
                }
                .buttonStyle(TextButtonStyle(color: Theme.link))
                .padding(.top, 4)
                .accessibilityHint("Opens the story this word comes from")
            }
        }
    }
}

#Preview {
    let model = BriefModel()
    return WordView()
        .environment(model)
        .frame(width: 420)
        .background(Edition.morning.backgroundTint)
}
