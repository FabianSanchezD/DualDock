import Cocoa

/// Decides which display you're using (pointer or focused window) and moves the Dock to the edge
/// configured for it.
final class DockSwitcher {
    let dock = DockController()

    /// Called after the Dock actually changes edge.
    var onDockMoved: (() -> Void)?

    private var activeDisplay: CGDirectDisplayID?
    private var pendingDisplay: CGDirectDisplayID?
    private var pendingCount = 0

    /// The display the Dock should follow right now.
    private func targetScreen() -> NSScreen? {
        if Settings.followMode == .window, AXIsProcessTrusted(),
           let w = AX.focusedWindow(), let f = AX.frame(w), let s = screen(forAXRect: f) {
            return s
        }
        return NSScreen.containing(NSEvent.mouseLocation)
    }

    /// Called on a timer.
    func tick() {
        guard Settings.enabled, NSScreen.screens.count > 1 else { return }
        guard NSEvent.pressedMouseButtons == 0 else { return } // don't move the Dock mid-drag
        guard let scr = targetScreen() else { return }
        let id = scr.displayID
        if id == activeDisplay { return }

        // Debounce: require the same display on two consecutive ticks (~0.3s) so brushing past a
        // screen edge doesn't make the Dock jump.
        if pendingDisplay == id { pendingCount += 1 } else { pendingDisplay = id; pendingCount = 1 }
        guard pendingCount >= 2 else { return }

        activeDisplay = id
        if let edge = Settings.edge(for: scr), dock.lastApplied != edge {
            dock.apply(edge)
            onDockMoved?()
        }
    }

    /// Forget the current display so the next tick re-evaluates (e.g. monitors changed).
    func invalidate() {
        activeDisplay = nil
        pendingDisplay = nil
    }

    /// Re-apply immediately after a settings change.
    func reapplyNow() {
        invalidate()
        guard let scr = targetScreen(), let edge = Settings.edge(for: scr) else { return }
        dock.apply(edge, force: true)
        activeDisplay = scr.displayID
        onDockMoved?()
    }
}
