import SwiftUI

/// A two-option switch ("Summary" / "Explain it simply") styled to match the panel.
struct SegmentedSwitch: View {
    /// `@Binding` lets this view read *and change* a value owned by someone else (the model).
    @Binding var isSecondSelected: Bool
    let first: String
    let second: String

    /// Lets the highlight slide between the two segments (a "matched geometry" animation).
    @Namespace private var highlight

    var body: some View {
        HStack(spacing: 4) {
            segment(first, selected: !isSecondSelected) { isSecondSelected = false }
            segment(second, selected: isSecondSelected) { isSecondSelected = true }
        }
        .padding(4)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.buttonRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.buttonRadius).strokeBorder(Theme.cardBorder))
    }

    private func segment(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.callout.weight(.medium))
                .foregroundStyle(selected ? Theme.textPrimary : Theme.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 9)
                            .fill(Theme.secondaryBorder.opacity(0.6))
                            .matchedGeometryEffect(id: "highlight", in: highlight)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(SegmentButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Gives each segment the same hover, press, focus and cursor behaviour as other buttons.
private struct SegmentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        InteractiveButton(configuration: configuration, cornerRadius: 9, pressedScale: 0.98) { _ in
            configuration.label
        }
    }
}

#Preview {
    @Previewable @State var simple = false
    SegmentedSwitch(isSecondSelected: $simple, first: "Summary", second: "Explain it simply")
        .padding()
        .frame(width: 420)
        .background(Theme.background)
}
