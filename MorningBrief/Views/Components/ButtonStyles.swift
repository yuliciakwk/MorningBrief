import SwiftUI

// A ButtonStyle decides how a button *looks* (and reacts to presses) while the Button itself
// keeps the behaviour (action, keyboard, accessibility). Writing our own styles means every
// button in the app looks and feels the same.

/// White, full-width call-to-action button.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.primaryButtonText)
            .frame(maxWidth: .infinity, minHeight: Theme.buttonHeight)
            .background(Theme.primaryButton, in: RoundedRectangle(cornerRadius: Theme.buttonRadius))
            .contentShape(RoundedRectangle(cornerRadius: Theme.buttonRadius))
    }
}

/// Transparent button with a thin outline.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: Theme.buttonHeight)
            .overlay(RoundedRectangle(cornerRadius: Theme.buttonRadius).strokeBorder(Theme.secondaryBorder))
            .contentShape(RoundedRectangle(cornerRadius: Theme.buttonRadius))
    }
}

/// Square outlined button holding an SF Symbol, e.g. the back arrow.
struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.textPrimary)
            .frame(width: Theme.buttonHeight, height: Theme.buttonHeight)
            .overlay(RoundedRectangle(cornerRadius: Theme.buttonRadius).strokeBorder(Theme.secondaryBorder))
            .contentShape(RoundedRectangle(cornerRadius: Theme.buttonRadius))
    }
}

/// Borderless text button for small actions like "‹ All stories".
struct TextButtonStyle: ButtonStyle {
    var color: Color = Theme.textSecondary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .foregroundStyle(color)
            .frame(minHeight: Theme.minTapSize)
            .contentShape(Rectangle())
    }
}

/// A row in the Overview list.
struct RowButtonStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(isSelected ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.buttonRadius))
            .contentShape(RoundedRectangle(cornerRadius: Theme.buttonRadius))
    }
}
