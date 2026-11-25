import SwiftUI
import WidgetKit

/// Medium: title, date, level + streak, four headlines and a reading progress bar.
struct MediumBriefView: View {
    let entry: BriefEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Morning Brief")
                    .font(Theme.serif(22))
                    .foregroundStyle(Theme.textPrimary)
                Text(dateText)
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                Spacer(minLength: 4)
                // Only worth showing once there's a real streak going.
                if entry.progress.streak() >= 2 {
                    Text("Lv \(entry.progress.level) · \(entry.progress.streak()) days")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(.bottom, 8)

            VStack(alignment: .leading, spacing: 5) {
                ForEach(entry.brief.stories.prefix(4)) { story in
                    HStack(spacing: 8) {
                        Text(story.topic.label)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(story.topic.tint)
                            .frame(width: 54, alignment: .leading)
                        Text(story.title)
                            .font(.caption)
                            .foregroundStyle(isRead(story) ? Theme.textTertiary : Theme.textBody)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 6)

            ReadingProgress(read: entry.readCount, total: entry.brief.stories.count)
        }
    }

    private var dateText: String {
        let date = DayKey.date(from: entry.brief.day) ?? entry.date
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    private func isRead(_ story: Story) -> Bool {
        entry.progress.readIDs(for: entry.brief.id).contains(story.id)
    }
}

/// Small: the top story's headline and how many more there are.
struct SmallBriefView: View {
    let entry: BriefEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let top = entry.brief.stories.first {
                Text(top.topic.label)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(top.topic.tint)
                Text(top.title)
                    .font(Theme.serif(16))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(4)
                    .minimumScaleFactor(0.85)
            }
            Spacer(minLength: 0)
            Text("\(max(0, entry.brief.stories.count - 1)) more stories")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Thin bar plus "2 of 5 read".
struct ReadingProgress: View {
    let read: Int
    let total: Int

    var body: some View {
        HStack(spacing: 10) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.cardBorder)
                    Capsule()
                        .fill(Theme.textPrimary)
                        .frame(width: total == 0 ? 0 : geo.size.width * Double(read) / Double(total))
                }
            }
            .frame(height: 3)
            Text("\(read) of \(total) read")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(Theme.textSecondary)
                .fixedSize()
        }
    }
}
