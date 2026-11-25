import SwiftUI

/// Shown after the last story: XP, level and the 4-week streak grid.
struct DoneView: View {
    @Environment(BriefModel.self) private var model

    private var progress: ProgressState { model.progress }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Done for today")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
                Text("You're caught up.")
                    .font(Theme.headline(32))
                    .foregroundStyle(Theme.textPrimary)
                Text("Next brief: tomorrow at 7:00 AM")
                    .font(.callout)
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.top, 32)
            .padding(.bottom, 28)

            VStack(spacing: 12) {
                LevelCard(progress: progress)
                StreakCard(progress: progress)
            }

            Button("Review today's stories") { model.reviewStories() }
                .buttonStyle(SecondaryButtonStyle())
                .padding(.top, 24)
                .padding(.bottom, Theme.pagePadding)
        }
        .padding(.horizontal, Theme.pagePadding)
    }
}

/// Level, today's XP and a bar showing progress to the next level.
struct LevelCard: View {
    let progress: ProgressState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Level \(progress.level)")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("+\(progress.xpEarned(on: DayKey.today())) XP today")
                    .font(.callout.weight(.medium).monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
            }

            // GeometryReader tells us how wide the card is, so the bar can fill a fraction of it.
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.cardBorder)
                    Capsule()
                        .fill(Theme.textPrimary)
                        .frame(width: geo.size.width * Double(progress.xpIntoLevel) / Double(ProgressState.xpPerLevel))
                }
            }
            .frame(height: 6)
            .animation(.smooth, value: progress.totalXP)

            Text("\(progress.xpIntoLevel) / \(ProgressState.xpPerLevel) XP · \(progress.xpToNextLevel) to Level \(progress.level + 1)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.textSecondary)
        }
        .cardStyle()
    }
}

/// A GitHub-style grid of the last 4 weeks (14 columns × 2 rows) plus the current streak.
struct StreakCard: View {
    @Environment(\.edition) private var edition
    let progress: ProgressState

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 14)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Last 4 weeks")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                let streak = progress.streak()
                Text("\(streak)-day streak")
                    .font(.callout.weight(.medium).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
            }

            LazyVGrid(columns: columns, spacing: 5) {
                ForEach(progress.recentDays()) { day in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color(for: day))
                        .aspectRatio(1, contentMode: .fit)
                        .overlay {
                            if day.isToday {
                                RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.textSecondary, lineWidth: 1)
                            }
                        }
                        .help(day.date.formatted(date: .abbreviated, time: .omitted))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(progress.recentDays().filter(\.isDone).count) briefs finished in the last 4 weeks")

            Text("Weekends off don't break your streak.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .cardStyle()
    }

    private func color(for day: ActivityDay) -> Color {
        if day.isDone { return edition.accent }
        if day.isWeekend { return Color.white.opacity(0.06) } // dimmer: weekends are optional
        return Theme.dashUnread
    }
}

extension View {
    /// The standard card look: #18181B fill, 1pt border, radius 16.
    func cardStyle() -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
            .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.cardBorder))
    }
}

#Preview {
    DoneView()
        .environment(BriefModel())
        .frame(width: 420, height: 760)
        .background(Theme.background)
}
