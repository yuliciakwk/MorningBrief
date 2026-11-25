import AppKit
import KeyboardShortcuts
import Observation
import SwiftUI

/// Owns the menu bar icon (NSStatusItem) and the panel (NSPopover).
///
/// We use AppKit here instead of SwiftUI's `MenuBarExtra` because we need to open the panel
/// from code (from the widget's URL and the global hotkey), and `MenuBarExtra` can't do that.
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    let model = BriefModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpStatusItem()
        setUpPopover()
        model.start()
        observeUnreadDot()

        // ⌥⌘B toggles the panel from anywhere.
        KeyboardShortcuts.onKeyUp(for: .togglePanel) { [weak self] in
            self?.togglePanel()
        }

        // After the Mac wakes up, check whether a new day's brief is due.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.refreshIfNeeded() }
        }
    }

    // MARK: - Setup

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }
        button.image = Self.statusImage(withDot: false)
        button.target = self
        button.action = #selector(togglePanel)
    }

    private func setUpPopover() {
        // `.transient` closes the popover when you click anywhere outside it.
        popover.behavior = .transient
        popover.delegate = self
        popover.animates = true
        popover.contentSize = Theme.panelSize
        popover.appearance = NSAppearance(named: .darkAqua) // dark mode only for v1

        // NSHostingController is the bridge that puts a SwiftUI view inside AppKit.
        // `.environment(model)` hands the shared model to every SwiftUI view inside.
        let root = RootView(closePanel: { [weak self] in self?.closePanel() })
            .environment(model)
        popover.contentViewController = NSHostingController(rootView: root)
    }

    // MARK: - Unread dot

    /// Re-draws the menu bar icon whenever `model.hasUnseenBrief` changes.
    ///
    /// `withObservationTracking` runs the first closure, notes which @Observable properties it read,
    /// and calls `onChange` once when any of them changes. We then update and start tracking again.
    private func observeUnreadDot() {
        let showDot = withObservationTracking {
            model.hasUnseenBrief
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeUnreadDot() }
        }
        statusItem.button?.image = Self.statusImage(withDot: showDot)
        statusItem.button?.setAccessibilityLabel(showDot ? "Morning Brief, new brief ready" : "Morning Brief")
    }

    /// The newspaper SF Symbol, optionally with a small dot in the top-right corner.
    static func statusImage(withDot: Bool) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        guard let symbol = NSImage(systemSymbolName: "newspaper", accessibilityDescription: "Morning Brief")?
            .withSymbolConfiguration(config) else { return nil }
        guard withDot else {
            symbol.isTemplate = true // lets macOS tint it for light/dark menu bars
            return symbol
        }

        let dot: CGFloat = 6
        let size = NSSize(width: symbol.size.width + 3, height: symbol.size.height + 2)
        let image = NSImage(size: size, flipped: false) { rect in
            symbol.draw(in: NSRect(x: 0, y: 0, width: symbol.size.width, height: symbol.size.height))
            let dotRect = NSRect(x: rect.maxX - dot, y: rect.maxY - dot, width: dot, height: dot)
            // Cut a gap around the dot so it doesn't blend into the symbol, then draw the dot.
            NSGraphicsContext.current?.compositingOperation = .clear
            NSBezierPath(ovalIn: dotRect.insetBy(dx: -1.5, dy: -1.5)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            NSColor.black.setFill()
            NSBezierPath(ovalIn: dotRect).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    // MARK: - Showing and hiding

    @objc func togglePanel() {
        popover.isShown ? closePanel() : showPanel()
    }

    func showPanel() {
        guard let button = statusItem.button, !popover.isShown else { return }
        // A menu bar app isn't "active" by default; activate it so the panel gets keyboard input.
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        model.panelDidOpen()
    }

    func closePanel() {
        popover.performClose(nil)
    }

    /// Handles morningbrief://open (from the widget). Also launches the app if it wasn't running.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard urls.contains(where: { $0.scheme == "morningbrief" }) else { return }
        // Wait one run-loop turn so the status item exists when we're launched by the URL.
        DispatchQueue.main.async { self.showPanel() }
    }

    // NSPopoverDelegate: called however the popover closes (click outside, esc, hotkey).
    func popoverDidClose(_ notification: Notification) {
        model.panelDidClose()
    }
}
