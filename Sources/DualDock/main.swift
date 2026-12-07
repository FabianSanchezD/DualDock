// DualDock — per-display Dock position + Rectangle-style window snapping.
// Entry point: a menu bar (accessory) app with no Dock icon.

import Cocoa

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
