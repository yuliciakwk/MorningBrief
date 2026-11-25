import AppKit

// Entry point. A menu bar app doesn't need a SwiftUI `App` with windows, so we start AppKit
// directly and let AppDelegate create the status item. The panel's content is still SwiftUI
// (see AppDelegate, which hosts SwiftUI views inside an NSPopover).
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
