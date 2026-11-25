import AppKit
import KeyboardShortcuts
import Observation
import os
import SwiftUI
import WidgetKit

/// Owns the menu bar icon (NSStatusItem) and the panel (NSPopover).
///
/// We use AppKit here instead of SwiftUI's `MenuBarExtra` because we need to open the panel
/// from code (from the widget's URL and the global hotkey), and `MenuBarExtra` can't do that.
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    let model: BriefModel
    private let log = Logger(subsystem: "com.yulikwok.morningbrief", category: "Panel")

    override init() {
        // Before the model loads progress: move data over from the old App Group, then check access.
        SharedStore.migrateFromLegacyGroupIfNeeded()
        SharedStore.logContainerStatus("App")
        model = BriefModel()
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        WidgetCenter.shared.reloadAllTimelines() // the widget may have drawn sample data before the fix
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
        popover.appearance = NSAppearance(named: .darkAqua) // dark mode only for v1

        // NSHostingController is the bridge that puts a SwiftUI view inside AppKit.
        // `.environment(model)` hands the shared model to every SwiftUI view inside.
        let root = RootView(closePanel: { [weak self] in self?.closePanel() })
            .environment(model)
        let host = NSHostingController(rootView: root)
        // The popover takes its size from the SwiftUI content, so it hugs what's on screen.
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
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
        guard !popover.isShown else { return }
        // A menu bar app isn't "active" by default; activate it so the panel gets keyboard input.
        NSApp.activate()
        fitPanelToScreen()
        if let button = statusItem.button, isStatusItemVisible {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        } else {
            // The icon is hidden (e.g. a full menu bar on a MacBook with a notch), so anchor the
            // panel to an invisible point at the top-right of the screen instead.
            let anchor = positionedFallbackAnchor()
            anchor.orderFrontRegardless()
            if let view = anchor.contentView {
                popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
            }
        }
        popover.contentViewController?.view.window?.makeKey()
        model.panelDidOpen()
    }

    /// At most 760pt tall on big screens; less on small ones (e.g. a 13" MacBook with the Dock showing),
    /// so the whole panel always fits below the menu bar.
    private func fitPanelToScreen() {
        let screen = statusItem.button?.window?.screen ?? NSScreen.main
        let available = (screen?.visibleFrame.height ?? Theme.panelSize.height) - 24 // room for the arrow
        model.maxPanelHeight = min(Theme.panelSize.height, max(480, available))
    }

    /// False when macOS has hidden our icon, which happens when the menu bar is too full and
    /// items end up behind the camera notch.
    private var isStatusItemVisible: Bool {
        guard let window = statusItem.button?.window,
              window.occlusionState.contains(.visible),
              let screen = window.screen ?? NSScreen.main
        else { return false }
        // On notched screens, anything left of the right-hand menu bar area is behind the notch.
        if let rightArea = screen.auxiliaryTopRightArea, window.frame.minX < rightArea.minX {
            return false
        }
        return screen.frame.contains(window.frame.origin)
    }

    /// A 1×1 transparent window just under the menu bar, near the right edge of the screen.
    private lazy var fallbackAnchor: NSWindow = {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
                              styleMask: .borderless, backing: .buffered, defer: true)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.ignoresMouseEvents = true
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        return window
    }()

    private func positionedFallbackAnchor() -> NSWindow {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let visible = screen.visibleFrame // the screen area below the menu bar
        let x = visible.maxX - Theme.panelSize.width / 2 - 12
        fallbackAnchor.setFrameOrigin(NSPoint(x: x, y: visible.maxY - 1))
        return fallbackAnchor
    }

    func closePanel() {
        popover.performClose(nil)
    }

    /// Handles morningbrief://open (from the widget). Also launches the app if it wasn't running.
    /// Also handles morningbrief://story/{id} (opens that story) and morningbrief://word
    /// (opens the Word card), both tapped in the widget.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first(where: { $0.scheme == "morningbrief" }) else { return }
        // Wait one run-loop turn so the status item exists when we're launched by the URL.
        DispatchQueue.main.async {
            if url.host == "word" {
                self.model.openWord() // the term, tapped in the widget
            } else if url.host == "story" {
                // URL.path is already percent-decoded: "/One shared tool, 178 hacked websites"
                self.model.openStory(id: String(url.path.dropFirst()))
            } else if self.model.screen != .settings {
                // A plain "open" (tapping elsewhere on the widget) shows the overview.
                self.model.reviewStories()
            }
            self.showPanel()
        }
    }

    // NSPopoverDelegate: called however the popover closes (click outside, esc, hotkey).
    func popoverDidClose(_ notification: Notification) {
        fallbackAnchor.orderOut(nil)
        model.panelDidClose()
    }
}
