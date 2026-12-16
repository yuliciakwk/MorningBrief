import SwiftUI

/// Night Skim (7:00 PM – 5:00 AM): what's left from today, built only from the cached brief.
///
/// Shows the first unread story, "This morning's word", the next unread story and when tomorrow's
/// brief arrives. If everything is read, it shows the lead story again.
struct NightView: View {
    @Environment(BriefModel.self) private var model

    private var picks: [Int] { model.nightStoryIndices }
    private var allRead: Bool { model.allRead }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelHeader(subtitle: subtitle)
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, Theme.pagePadding)
                .padding(.bottom, 16)

            if let first = picks.first {
                storyButton(first, label: allRead ? "You read everything today" : "Still to read", isLead: true)
            }

            if let term = model.brief.term {
                WordSection(term: term) { model.openWord() }
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.vertical, 4)
            }

            if picks.count > 1 {
                storyButton(picks[1], label: "Still unread", isLead: false)
            }

            Label("\(Edition.arrivalDay(on: Date())) · New Skim at \(arrivalTime)", systemImage: "sunrise")
                .font(.system(size: 15))
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, 12)
                .padding(.bottom, 20)

            KeyHintsFooter(hints: ["↑↓ choose", "↵ open", "esc close", "⌥⌘B anywhere"])
        }
    }

    /// One story row. The lead is the screen's single bold headline; the other is regular weight.
    private func storyButton(_ index: Int, label: String, isLead: Bool) -> some View {
        let story = model.stories[index]
        return Button { model.open(index) } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(label) · \(story.topic.label)")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textSecondary)
                Text(story.title)
                    .font(isLead ? Theme.headline(24) : .system(size: 17))
                    .tracking(isLead ? Theme.headlineTracking : 0)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if isLead {
                    HighlightedText(text: story.widgetText, highlight: story.highlight)
                        .font(.system(size: 17))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(RowButtonStyle(isSelected: model.isKeyboardSelecting && model.selectedIndex == index))
        .padding(.horizontal, 12)
    }

    private var subtitle: String {
        let left = model.stories.count - model.readCount
        let date = DayKey.date(from: model.brief.day) ?? Date()
        let day = date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        return left == 0 ? "\(day) · all \(model.stories.count) read" : "\(day) · \(left) left to read"
    }

    private var arrivalTime: String {
        let date = Calendar.current.date(bySettingHour: Edition.newBriefHour, minute: 0, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}

#Preview {
    NightView()
        .environment(BriefModel())
        .environment(\.edition, .night)
        .frame(width: 420)
        .background(Edition.night.backgroundTint)
}
