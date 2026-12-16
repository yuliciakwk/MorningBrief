import SwiftUI

/// Topics, API key, sample data switch and a manual refresh.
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

                topicsCard
                apiKeyCard
                sampleDataCard
                refreshCard
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.bottom, Theme.pagePadding)
        }
    }

    /// One switch per topic; under Politics, the region switches.
    private var topicsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Topics")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            ForEach(SkimTopic.allCases) { topic in
                topicToggle(topic)
                if topic == .politics, model.enabledTopics.contains(.politics) {
                    regionToggles
                }
            }
            Text("Each topic gets its own Skim every morning: one Claude call per topic.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardStyle()
    }

    private func topicToggle(_ topic: SkimTopic) -> some View {
        let isOn = model.enabledTopics.contains(topic)
        let binding = Binding(get: { isOn }, set: { model.setTopic(topic, enabled: $0) })
        return Toggle(isOn: binding) {
            HStack(spacing: 8) {
                Circle().fill(topic.accent).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(topic.name).foregroundStyle(Theme.textPrimary)
                Spacer() // pushes the switch to the right, like the other cards
            }
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        // The last topic that's on can't be turned off.
        .disabled(isOn && model.enabledTopics.count == 1)
    }

    private var regionToggles: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(PoliticsRegion.allCases) { region in
                let isOn = model.politicsRegions.contains(region)
                Toggle(region.label, isOn: Binding(get: { isOn }, set: { model.setRegion(region, enabled: $0) }))
                    .toggleStyle(.checkbox)
                    .foregroundStyle(Theme.textBody)
                    .disabled(isOn && model.politicsRegions.count == 1)
            }
            Text("Neutral summaries from outlets across the spectrum. Region changes apply at the next update.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 16)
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
                    .foregroundStyle(model.hasAPIKey ? Theme.success : Theme.textTertiary)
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
                Text(errorMessage).font(.caption).foregroundStyle(Theme.error)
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
            Text("Today's Skim")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(statusLines, id: \.self) { line in
                    Text(line)
                        .font(.callout)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button(model.loadState == .loading ? "Updating…" : "Refresh now") { model.refresh() }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.useSampleData || model.loadState == .loading)
            Text(apiUsageText)
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .cardStyle()
    }

    /// One line per enabled topic, plus a line for the last update if it failed or found nothing new.
    private var statusLines: [String] {
        if model.useSampleData { return ["Sample data is on. Turn it off to load real news."] }
        var lines = model.enabledTopics.map { "\($0.name) · \(status(of: $0))" }
        if case .failed(let message) = model.loadState { lines.append("Last update failed: \(message)") }
        if model.loadState == .upToDate { lines.append("Already up to date · no new headlines.") }
        return lines
    }

    private func status(of topic: SkimTopic) -> String {
        let brief = model.brief(for: topic)
        let time = brief.generatedAt.formatted(date: .abbreviated, time: .shortened)
        switch brief.kind {
        case .live: return "Summarised by Claude · updated \(time)."
        case .headlines:
            if let reason = model.summaryErrors[topic] { return "Headlines only. Summaries failed: \(reason) · updated \(time)." }
            return "Headlines only (no summaries) · updated \(time)."
        case .sample: return "Not loaded yet."
        }
    }

    private var apiUsageText: String {
        let count = model.apiCallsThisMonth
        return "\(count) Claude API \(count == 1 ? "call" : "calls") this month. Refresh only calls Claude for a topic when its headlines change."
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
