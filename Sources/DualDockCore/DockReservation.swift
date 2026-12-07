import CoreGraphics

/// Pure math for keeping the Dock's strip of a display free of windows.
public enum DockReservation {
    /// How much room the Dock takes on a display right now, from its frame and visible frame
    /// (Cocoa coordinates). Nil if the Dock isn't on this display.
    public static func dockInset(screen f: CGRect, visible v: CGRect) -> CGFloat? {
        let inset = max(v.minX - f.minX, f.maxX - v.maxX, v.minY - f.minY)
        return inset > 0 && inset < 400 ? inset : nil
    }

    /// Area windows may use on a display whose Dock edge is `edge`, **even if the Dock is on
    /// another display right now**. Cocoa coordinates (y up).
    public static func usableArea(screen f: CGRect, visible v: CGRect, edge: DockEdge, thickness t: CGFloat) -> CGRect {
        let menuBar = f.maxY - v.maxY // the Dock is never on top, so this is just the menu bar
        var r = CGRect(x: f.minX, y: f.minY, width: f.width, height: f.height - menuBar)
        switch edge {
        case .left: r.origin.x += t; r.size.width -= t
        case .right: r.size.width -= t
        case .bottom: r.origin.y += t; r.size.height -= t
        }
        return r
    }

    /// New frame for a window at `f` that pokes into the Dock strip, or nil if it's fine.
    /// Large windows shrink; small ones slide out of the way. Windows hanging off the display on
    /// purpose are left alone. All rects in Accessibility coordinates (y down).
    public static func fit(_ f: CGRect, usable u: CGRect, screen sf: CGRect) -> CGRect? {
        guard f.width > 50, f.height > 50 else { return nil }
        var r = f
        if r.maxY > u.maxY + 1, r.maxY <= sf.maxY + 2 {            // bottom Dock
            r.size.height = min(r.height, u.height)
            r.origin.y = max(u.minY, min(r.minY, u.maxY - r.height))
        }
        if r.minX < u.minX - 1, r.minX >= sf.minX - 2 {            // left Dock
            r.size.width = min(r.width, u.width)
            r.origin.x = min(max(r.minX, u.minX), u.maxX - r.width)
        }
        if r.maxX > u.maxX + 1, r.maxX <= sf.maxX + 2 {            // right Dock
            r.size.width = min(r.width, u.width)
            r.origin.x = max(u.minX, min(r.minX, u.maxX - r.width))
        }
        return Layout.isRoughly(r, f, tolerance: 1) ? nil : r
    }
}
