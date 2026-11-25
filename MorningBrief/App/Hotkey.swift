import KeyboardShortcuts

// Registers ⌥⌘B as a global shortcut: it works even when another app is in front.
// (Global hotkeys normally need Carbon APIs; the KeyboardShortcuts package wraps them for us.)
extension KeyboardShortcuts.Name {
    static let togglePanel = Self("togglePanel", default: .init(.b, modifiers: [.command, .option]))
}
