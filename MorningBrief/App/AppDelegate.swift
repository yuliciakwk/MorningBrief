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
        quitOtherCopies()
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

    // MARK: - One copy at a time

    /// Two copies (e.g. the installed app and an Xcode run) would both refresh at 7:00 and
    /// overwrite each other's brief, so the newest launch asks every other copy to quit.
    ///
    /// A sandboxed app can't quit other processes directly, so we broadcast a system-wide
    /// "distributed notification" carrying our process ID, and each copy quits if it isn't us.
    /// (Sandboxed apps may only attach a plain string, which is why the ID goes in `object`.)
    private static let newCopyLaunched = Notification.Name("com.yulikwok.morningbrief.newCopyLaunched")

    private func quitOtherCopies() {
        let myID = String(ProcessInfo.processInfo.processIdentifier)
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: Self.newCopyLaunched, object: nil, queue: .main) { note in
            guard let senderID = note.object as? String, senderID != myID else { return }
            NSApp.terminate(nil) // a newer copy started; let it take over
        }
        center.postNotificationName(Self.newCopyLaunched, object: myID, userInfo: nil, deliverImmediately: true)
    }

    // MARK: - Setup

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        // Undo an earlier removal from the menu bar. (The System Settings → Menu Bar switch
        // still wins; if that's off, the panel shows a "Menu bar icon is hidden" note.)
        statusItem.isVisible = true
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
        statusItem.button?.setAccessibilityLabel(showDot ? "Skim, new Skim ready" : "Skim")
        statusItem.button?.toolTip = showDot ? "Skim: new Skim ready" : "Skim"
    }

    /// The newspaper SF Symbol, optionally with a small dot in the top-right corner.
    static func statusImage(withDot: Bool) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        guard let symbol = NSImage(systemSymbolName: "newspaper", accessibilityDescription: "Skim")?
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

    /// The one way the panel opens: clicking the icon, ⌥⌘B and widget links all come here, so it
    /// always appears in the same spot, hanging from the menu bar icon.
    func showPanel() {
        guard statusItem != nil else { return } // not launched yet; the URL handler waits for it
        guard !popover.isShown else { focusPanel(); return }
        fitPanelToScreen()
        model.isMenuBarIconHidden = !isStatusItemPlaced
        if model.isMenuBarIconHidden {
            log.error("Menu bar icon is hidden by macOS (System Settings → Menu Bar, or a full menu bar), so the panel can't hang from it")
        }
        if let button = statusItem.button, isStatusItemPlaced {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        } else {
            // macOS is hiding our icon (switched off in System Settings → Menu Bar, or no room),
            // so anchoring to it would put the panel off-screen. Use a point at the top right instead.
            let anchor = positionedFallbackAnchor()
            anchor.orderFrontRegardless()
            if let view = anchor.contentView {
                popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
            }
        }
        focusPanel()
        model.panelDidOpen()
        log.notice("Panel opened. Anchored to \(self.isStatusItemPlaced ? "status item" : "fallback", privacy: .public); icon at \(NSStringFromRect(self.statusItem.button?.window?.frame ?? .zero), privacy: .public), panel at \(NSStringFromRect(self.popover.contentViewController?.view.window?.frame ?? .zero), privacy: .public)")
    }

    /// A menu bar app isn't "active" by default; activate it so the panel gets keyboard input.
    private func focusPanel() {
        NSApp.activate()
        popover.contentViewController?.view.window?.makeKey()
    }

    /// True once macOS has put our icon's window on a screen. Right after a launch (e.g. from a
    /// widget tap) this is briefly false, which used to send the panel to the fallback spot.
    /// When the app is launched by a URL, the URL arrives before applicationDidFinishLaunching,
    /// so the status item may not even exist yet (hence `statusItem?`).
    /// The window also starts out zero-height at (0, 0), so check it really sits in the menu bar.
    private var isStatusItemPlaced: Bool {
        guard let window = statusItem?.button?.window, let screen = window.screen else { return false }
        return window.frame.height > 0 && window.frame.minY >= screen.visibleFrame.maxY - 1
    }

    /// Runs `action` as soon as the icon has been placed (checks every 50 ms, gives up after 3 s).
    private func whenStatusItemIsPlaced(attempt: Int = 0, _ action: @escaping () -> Void) {
        if isStatusItemPlaced || (statusItem != nil && attempt >= 60) { return action() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            self.whenStatusItemIsPlaced(attempt: attempt + 1, action)
        }
    }

    /// At most 760pt tall on big screens; less on small ones (e.g. a 13" MacBook with the Dock showing),
    /// so the whole panel always fits below the menu bar.
    private func fitPanelToScreen() {
        let screen = statusItem.button?.window?.screen ?? NSScreen.main
        let available = (screen?.visibleFrame.height ?? Theme.panelSize.height) - 24 // room for the arrow
        model.maxPanelHeight = min(Theme.panelSize.height, max(480, available))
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
    /// (opens the Word card), both tapped in the widget. Each can carry ?topic=… to switch topic.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first(where: { $0.scheme == "morningbrief" }) else { return }
        whenStatusItemIsPlaced {
            self.showPanel() // same spot as clicking the icon or ⌥⌘B
            self.navigate(to: url)
        }
    }

    private func navigate(to url: URL) {
        // Widget links say which topic they belong to: "…?topic=finance".
        if let topic = SkimLink.topic(in: url) { model.selectTopic(topic) }
        if url.host == "word" {
            model.openWord() // the term, tapped in the widget
        } else if url.host == "story" {
            // URL.path is already percent-decoded: "/One shared tool, 178 hacked websites"
            model.openStory(id: String(url.path.dropFirst()))
        } else if model.screen != .settings {
            // A plain "open" (tapping elsewhere on the widget) shows the overview.
            model.reviewStories()
        }
    }

    // NSPopoverDelegate: called however the popover closes (click outside, esc, hotkey).
    func popoverDidClose(_ notification: Notification) {
        fallbackAnchor.orderOut(nil)
        model.panelDidClose()
    }
}
