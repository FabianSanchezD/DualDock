import Cocoa

enum DockMetrics {
    /// Last measured Dock thickness (points). Measured from whichever display currently has the Dock.
    static var thickness: CGFloat {
        get {
            let v = UserDefaults.standard.double(forKey: "dockThickness")
            if v > 0 { return v }
            let tile = CFPreferencesCopyAppValue("tilesize" as CFString, "com.apple.dock" as CFString) as? Double ?? 48
            return tile + 16
        }
        set { UserDefaults.standard.set(Double(newValue), forKey: "dockThickness") }
    }

    /// Called on a timer: read how much space the Dock currently takes on its display.
    static func measure() {
        for s in NSScreen.screens {
            let f = s.frame, v = s.visibleFrame
            let inset = max(v.minX - f.minX, f.maxX - v.maxX, v.minY - f.minY)
            if inset > 0, inset < 400 {
                if abs(inset - thickness) > 0.5 { thickness = inset }
                return
            }
        }
    }

    /// Area a window may occupy on `s`, in AX (top-left) coordinates.
    /// If a Dock edge is configured for this display, that edge is always reserved — even while the
    /// Dock is currently on another monitor — so maximized/snapped windows never end up under it.
    static func usableAX(_ s: NSScreen) -> CGRect {
        let f = s.frame, v = s.visibleFrame
        guard Settings.enabled, Settings.reserveDock, NSScreen.screens.count > 1,
              let edge = Settings.edge(for: s) else { return flipRect(v) }
        let menuBar = f.maxY - v.maxY // the Dock is never on top, so this is just the menu bar
        var r = CGRect(x: f.minX, y: f.minY, width: f.width, height: f.height - menuBar)
        let t = thickness
        switch edge {
        case .left: r.origin.x += t; r.size.width -= t
        case .right: r.size.width -= t
        case .bottom: r.origin.y += t; r.size.height -= t
        }
        return flipRect(r)
    }
}
