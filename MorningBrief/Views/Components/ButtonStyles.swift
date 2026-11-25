import AppKit
import SwiftUI

// A ButtonStyle decides how a button *looks* (and reacts to hover/press/focus) while the Button
// itself keeps the behaviour (action, keyboard, accessibility). Writing our own styles means
// every button in the app feels the same.
//
// All styles share `InteractiveButton` below, which adds:
//   • hover highlight      (via .onHover)
//   • pressed state        (scale 0.97 + slight dim)
//   • keyboard focus mark  (only on the one button you've Tabbed to; no system blue ring)
//   • pointing-hand cursor

/// White, full-width call-to-action button.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        InteractiveButton(configuration: configuration, cornerRadius: Theme.buttonRadius) { hovered in
            configuration.label
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.primaryButtonText)
                .frame(maxWidth: .infinity, minHeight: Theme.buttonHeight)
                .background(
                    Theme.primaryButton.opacity(hovered ? 0.9 : 1),
                    in: RoundedRectangle(cornerRadius: Theme.buttonRadius)
                )
        }
    }
}

/// Transparent button with a thin outline.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        InteractiveButton(configuration: configuration, cornerRadius: Theme.buttonRadius) { hovered in
            configuration.label
                .font(.body.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: Theme.buttonHeight)
                .background(hovered ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.buttonRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.buttonRadius).strokeBorder(Theme.secondaryBorder))
        }
    }
}

/// Square outlined button holding an SF Symbol, e.g. the back arrow.
struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        InteractiveButton(configuration: configuration, cornerRadius: Theme.buttonRadius) { hovered in
            configuration.label
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: Theme.buttonHeight, height: Theme.buttonHeight)
                .background(hovered ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.buttonRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.buttonRadius).strokeBorder(Theme.secondaryBorder))
        }
    }
}

/// Borderless text button for small actions like "‹ All stories" or "Read original ↗".
struct TextButtonStyle: ButtonStyle {
    var color: Color = Theme.textSecondary

    func makeBody(configuration: Configuration) -> some View {
        InteractiveButton(configuration: configuration, cornerRadius: 8) { hovered in
            configuration.label
                .font(.callout.weight(.medium))
                .foregroundStyle(hovered ? Theme.textPrimary : color)
                .frame(minHeight: Theme.minTapSize)
        }
    }
}

/// A row in the Overview list. `isSelected` is the keyboard (↑↓) selection.
struct RowButtonStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        InteractiveButton(configuration: configuration, cornerRadius: Theme.buttonRadius, pressedScale: 0.99) { hovered in
            configuration.label
                .background(
                    hovered || isSelected ? Theme.hover : .clear,
                    in: RoundedRectangle(cornerRadius: Theme.buttonRadius)
                )
        }
    }
}

// MARK: - Shared behaviour

/// Wraps a button's look and adds hover, press, focus and cursor behaviour.
/// It's a View (not just a function) because it needs its own `@State` to remember hovering.
struct InteractiveButton<Content: View>: View {
    let configuration: ButtonStyleConfiguration
    var cornerRadius: CGFloat
    var pressedScale: CGFloat = 0.97
    /// Builds the button's look; receives whether the mouse is over it.
    @ViewBuilder var content: (_ hovered: Bool) -> Content

    @State private var isHovered = false
    @State private var pushedCursor = false
    @Environment(\.isFocused) private var isFocused
    @Environment(\.panelHasRootFocus) private var panelHasRootFocus
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `isFocused` is also true when the *panel* has focus (it's the nearest focusable ancestor of
    /// every button). So only treat the button as focused when the panel itself isn't.
    private var hasOwnFocus: Bool { isFocused && !panelHasRootFocus }

    var body: some View {
        content(isHovered && isEnabled)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
            .focusEffectDisabled() // hide the system's blue focus ring
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .overlay {
                if hasOwnFocus {
                    RoundedRectangle(cornerRadius: cornerRadius + 3)
                        .strokeBorder(Theme.textSecondary.opacity(0.55), lineWidth: 1.5)
                        .padding(-3)
                }
            }
            .onHover { hovering in
                isHovered = hovering
                setCursor(hovering && isEnabled)
            }
            // If the screen changes while the mouse is over the button, put the cursor back.
            .onDisappear { setCursor(false) }
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.12), value: isHovered)
    }

    private func setCursor(_ pointing: Bool) {
        if pointing, !pushedCursor {
            NSCursor.pointingHand.push()
            pushedCursor = true
        } else if !pointing, pushedCursor {
            NSCursor.pop()
            pushedCursor = false
        }
    }
}

extension EnvironmentValues {
    /// True while the panel's root view holds keyboard focus (set by RootView).
    @Entry var panelHasRootFocus = false
}

#Preview {
    VStack(spacing: 12) {
        Button("Start reading") {}.buttonStyle(PrimaryButtonStyle())
        Button("Review today's stories") {}.buttonStyle(SecondaryButtonStyle())
        HStack {
            Button {} label: { Image(systemName: "arrow.left") }.buttonStyle(IconButtonStyle())
            Button("Read original ↗") {}.buttonStyle(TextButtonStyle(color: Theme.link))
        }
    }
    .padding(24)
    .frame(width: 420)
    .background(Theme.background)
}
