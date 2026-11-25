import SwiftUI

/// Rounded "pill" label, e.g. the topic on a story card or the "Big story" badge.
struct Pill: View {
    let text: String
    let foreground: Color
    let background: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(background, in: Capsule())
    }
}

extension Pill {
    static func topic(_ topic: Topic) -> Pill {
        Pill(text: topic.label, foreground: topic.tint, background: topic.pillBackground)
    }

    static var bigStory: Pill {
        Pill(text: "Big story", foreground: Theme.bigStoryText, background: Theme.bigStoryBackground)
    }
}

#Preview {
    HStack {
        ForEach(Topic.allCases, id: \.self) { Pill.topic($0) }
        Pill.bigStory
    }
    .padding()
    .background(Theme.background)
}
