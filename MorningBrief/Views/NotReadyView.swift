import SwiftUI

/// Shown before 7:00 AM when today's brief hasn't been made yet.
struct NotReadyView: View {
    @Environment(BriefModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: "sunrise")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(Theme.textSecondary)
                .padding(.bottom, 20)
                .accessibilityHidden(true)
            Text("Not ready yet")
                .font(.callout.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
                .padding(.bottom, 8)
            Text("Your brief arrives at \(arrivalTime).")
                .headlineFont(32)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 32)
            Button("Read yesterday's brief") { model.readPreviousBrief() }
                .buttonStyle(SecondaryButtonStyle())
                .padding(.bottom, Theme.pagePadding)
        }
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 48)
    }

    private var arrivalTime: String {
        let date = Calendar.current.date(bySettingHour: FeedConfig.refreshHour, minute: 0, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}

/// A slim banner at the top of the Overview, e.g. "Couldn't update · Retry".
struct StatusBanner: View {
    let message: String
    var actionTitle: String?
    var action: () -> Void = {}

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(Theme.headerLabel)
                .accessibilityHidden(true)
            Text(message)
                .font(.callout)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(2) // room for a failure reason like "Summaries failed: …"
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let actionTitle {
                Button(actionTitle, action: action)
                    .buttonStyle(TextButtonStyle(color: Theme.link))
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.buttonRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.buttonRadius).strokeBorder(Theme.cardBorder))
    }
}

#Preview {
    NotReadyView()
        .environment(BriefModel())
        .frame(width: 420, height: 760)
        .background(Theme.background)
}
