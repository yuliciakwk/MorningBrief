import SwiftUI

/// API key, sample data switch and a manual refresh.
struct SettingsView: View {
    @Environment(BriefModel.self) private var model
    /// `@State` is storage owned by this view. Here it holds what you type before saving.
    @State private var keyInput = ""
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button { model.reviewStories() } label: {
                    Label("Back", systemImage: "chevron.left").padding(.horizontal, 8)
                }
                .buttonStyle(TextButtonStyle())
                Spacer()
            }
            .padding(.horizontal, Theme.pagePadding - 8)
            .padding(.vertical, 6)

            VStack(alignment: .leading, spacing: 12) {
                Text("Settings")
                    .headlineFont(28)
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.bottom, 8)

                apiKeyCard
                sampleDataCard
                refreshCard
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.bottom, Theme.pagePadding)
        }
    }

    private var apiKeyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Anthropic API key")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(model.hasAPIKey ? "Saved" : "Not set")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(model.hasAPIKey ? Topic.bigTech.tint : Theme.textTertiary)
            }

            // SecureField hides what you type, like a password box.
            SecureField(model.hasAPIKey ? "Paste a new key to replace it" : "sk-ant-…", text: $keyInput)
                .textFieldStyle(.plain)
                .font(.body.monospaced())
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: Theme.minTapSize)
                .background(Theme.background, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.secondaryBorder))
                .onSubmit(save)

            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(Topic.security.tint)
            }

            HStack(spacing: 10) {
                Button("Save key", action: save)
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(keyInput.trimmingCharacters(in: .whitespaces).isEmpty)
                if model.hasAPIKey {
                    Button("Remove") { model.removeAPIKey() }
                        .buttonStyle(SecondaryButtonStyle())
                        .frame(width: 110)
                }
            }

            Text("Stored in your Mac's Keychain, never in the app's files. Create a key at console.anthropic.com.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardStyle()
    }

    private var sampleDataCard: some View {
        // A custom Binding: reading gives the model's value, writing calls a model method.
        let binding = Binding(get: { model.useSampleData }, set: { model.setSampleData($0) })
        return Toggle(isOn: binding) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Use sample stories")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Text("Shows five built-in stories instead of today's news.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .toggleStyle(.switch)
        .cardStyle()
    }

    private var refreshCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Today's brief")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            Text(statusText)
                .font(.callout)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(model.loadState == .loading ? "Updating…" : "Refresh now") { model.refresh() }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.useSampleData || model.loadState == .loading)
            Text(apiUsageText)
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .cardStyle()
    }

    private var statusText: String {
        if model.useSampleData { return "Sample data is on. Turn it off to load real news." }
        if case .failed(let message) = model.loadState { return "Last update failed: \(message)" }
        let time = model.brief.generatedAt.formatted(date: .abbreviated, time: .shortened)
        if model.loadState == .upToDate { return "Already up to date · no new headlines since \(time)." }
        switch model.brief.kind {
        case .live: return "Summarised by Claude · updated \(time)."
        case .headlines:
            if let reason = model.summaryError { return "Headlines only. Summaries failed: \(reason) · updated \(time)." }
            return "Headlines only (no summaries) · updated \(time)."
        case .sample: return "Not loaded yet."
        }
    }

    private var apiUsageText: String {
        let count = model.apiCallsThisMonth
        return "\(count) Claude API \(count == 1 ? "call" : "calls") this month. Refresh only calls Claude when the headlines change."
    }

    private func save() {
        do {
            try model.saveAPIKey(keyInput)
            keyInput = ""
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    SettingsView()
        .environment(BriefModel())
        .frame(width: 420, height: 760)
        .background(Theme.background)
}
