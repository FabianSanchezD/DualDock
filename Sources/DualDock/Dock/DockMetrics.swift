import Cocoa
import DualDockCore

/// Live Dock measurements and the Dock-aware usable area of each display.
enum DockMetrics {
    /// Last measured Dock thickness in points, from whichever display currently has the Dock.
    static var thickness: CGFloat {
        get {
            let v = UserDefaults.standard.double(forKey: "dockThickness")
            if v > 0 { return v }
            let tile = CFPreferencesCopyAppValue("tilesize" as CFString, "com.apple.dock" as CFString) as? Double ?? 48
            return tile + 16
        }
        set { UserDefaults.standard.set(Double(newValue), forKey: "dockThickness") }
    }

    /// Re-measure the Dock (called on a timer, so size / auto-hide changes are picked up).
    static func measure() {
        for s in NSScreen.screens {
            if let inset = DockReservation.dockInset(screen: s.frame, visible: s.visibleFrame) {
                if abs(inset - thickness) > 0.5 { thickness = inset }
                return
            }
        }
    }

    /// Area a window may occupy on `s`, in Accessibility coordinates. If a Dock edge is configured
    /// for this display, that edge is reserved even while the Dock is on another monitor.
    static func usableAX(_ s: NSScreen) -> CGRect {
        guard Settings.enabled, Settings.reserveDock, NSScreen.screens.count > 1,
              let edge = Settings.edge(for: s) else { return flipRect(s.visibleFrame) }
        return flipRect(DockReservation.usableArea(screen: s.frame, visible: s.visibleFrame,
                                                   edge: edge, thickness: thickness))
    }
}
