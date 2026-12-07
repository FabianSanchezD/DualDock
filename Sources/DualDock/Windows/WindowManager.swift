import Cocoa
import ApplicationServices

final class WindowManager {
    // Tracking for "auto-resize when dragged to another display".
    private var trackedWindow: AXUIElement?
    private var trackedDisplay: CGDirectDisplayID?
    private var trackedFrame: CGRect?

    // Pre-snap frames, for Restore and for "drag a snapped window away → original size".
    private struct Snap { let window: AXUIElement; let original: CGRect; var snapped: CGRect }
    private var snaps: [Snap] = []

    private func usable(_ s: NSScreen) -> CGRect { DockMetrics.usableAX(s) }

    /// Target frame (AX coords) for an action applied to a window with frame `f` on screen `scr`.
    func targetRect(_ action: WindowAction, frame f: CGRect, screen scr: NSScreen) -> CGRect? {
        let v = usable(scr)
        let hw = (v.width / 2).rounded(), hh = (v.height / 2).rounded()
        let portrait = v.height > v.width
        // Thirds go along the long side of the display.
        func thirds(_ start: Int, _ count: Int) -> CGRect {
            if portrait {
                let t = (v.height / 3).rounded()
                return CGRect(x: v.minX, y: v.minY + t * CGFloat(start), width: v.width,
                              height: start + count == 3 ? v.maxY - (v.minY + t * CGFloat(start)) : t * CGFloat(count))
            }
            let t = (v.width / 3).rounded()
            return CGRect(x: v.minX + t * CGFloat(start), y: v.minY,
                          width: start + count == 3 ? v.maxX - (v.minX + t * CGFloat(start)) : t * CGFloat(count),
                          height: v.height)
        }

        switch action {
        case .leftHalf: return CGRect(x: v.minX, y: v.minY, width: hw, height: v.height)
        case .rightHalf: return CGRect(x: v.maxX - hw, y: v.minY, width: hw, height: v.height)
        case .topHalf: return CGRect(x: v.minX, y: v.minY, width: v.width, height: hh)
        case .bottomHalf: return CGRect(x: v.minX, y: v.maxY - hh, width: v.width, height: hh)
        case .topLeft: return CGRect(x: v.minX, y: v.minY, width: hw, height: hh)
        case .topRight: return CGRect(x: v.maxX - hw, y: v.minY, width: hw, height: hh)
        case .bottomLeft: return CGRect(x: v.minX, y: v.maxY - hh, width: hw, height: hh)
        case .bottomRight: return CGRect(x: v.maxX - hw, y: v.maxY - hh, width: hw, height: hh)
        case .firstThird: return thirds(0, 1)
        case .centerThird: return thirds(1, 1)
        case .lastThird: return thirds(2, 1)
        case .firstTwoThirds: return thirds(0, 2)
        case .lastTwoThirds: return thirds(1, 2)
        case .maximize: return v
        case .maximizeHeight: return CGRect(x: f.minX, y: v.minY, width: min(f.width, v.width), height: v.height)
        case .center:
            let sz = CGSize(width: min(f.width, v.width), height: min(f.height, v.height))
            return CGRect(x: v.midX - sz.width / 2, y: v.midY - sz.height / 2, width: sz.width, height: sz.height)
        case .restore:
            return nil
        case .nextDisplay, .previousDisplay:
            let screens = NSScreen.screens.sorted {
                $0.frame.minX != $1.frame.minX ? $0.frame.minX < $1.frame.minX : $0.frame.minY < $1.frame.minY
            }
            guard screens.count > 1, let i = screens.firstIndex(of: scr) else { return nil }
            let step = action == .nextDisplay ? 1 : -1
            let dst = screens[(i + step + screens.count) % screens.count]
            return scaled(f, from: v, to: usable(dst))
        }
    }

    func perform(_ action: WindowAction) {
        guard AXIsProcessTrusted() else { PermissionHelper.promptAccessibility(); return }
        guard let w = AX.focusedWindow(), let f = AX.frame(w), let scr = screen(forAXRect: f) else {
            NSSound.beep(); return
        }
        if action == .restore {
            guard let i = snaps.firstIndex(where: { CFEqual($0.window, w) }) else { NSSound.beep(); return }
            AX.setFrame(w, snaps[i].original)
            snaps.remove(at: i)
            remember(w)
            return
        }
        guard let target = targetRect(action, frame: f, screen: scr) else { NSSound.beep(); return }
        apply(target, to: w, previous: f)
    }

    /// Moves/resizes a window and records its pre-snap frame.
    func apply(_ target: CGRect, to w: AXUIElement, previous f: CGRect) {
        let t = target.integral
        if let i = snaps.firstIndex(where: { CFEqual($0.window, w) }) {
            // Already snapped by us and untouched since → keep the true original.
            if isRoughly(f, snaps[i].snapped) { snaps[i].snapped = t } else { snaps[i] = Snap(window: w, original: f, snapped: t) }
        } else {
            snaps.append(Snap(window: w, original: f, snapped: t))
            if snaps.count > 100 { snaps.removeFirst() }
        }
        AX.setFrame(w, t)
        remember(w)
    }

    /// Rectangle behaviour: when you start dragging a window we snapped, it goes back to its
    /// original size, keeping the same spot under the pointer.
    func unsnapForDrag(_ w: AXUIElement, startFrame f: CGRect, mouse: NSPoint) {
        guard let i = snaps.firstIndex(where: { CFEqual($0.window, w) }), isRoughly(f, snaps[i].snapped) else { return }
        let orig = snaps[i].original.size
        snaps.remove(at: i)
        guard let cur = AX.frame(w) else { return }
        let mx = mouse.x
        let rx = (mx - cur.minX) / max(cur.width, 1)
        let newX = mx - rx * orig.width
        let newY = cur.minY // keep the title bar under the pointer
        AX.setFrame(w, CGRect(x: newX, y: newY, width: orig.width, height: orig.height))
    }

    /// Maps a frame proportionally from one usable area to another (keeps relative position + size).
    func scaled(_ f: CGRect, from src: CGRect, to dst: CGRect) -> CGRect {
        if isRoughly(f, src) { return dst } // maximized stays maximized
        let sx = dst.width / src.width, sy = dst.height / src.height
        let r = CGRect(x: dst.minX + (f.minX - src.minX) * sx,
                       y: dst.minY + (f.minY - src.minY) * sy,
                       width: f.width * sx, height: f.height * sy)
        return clamp(r, into: dst)
    }

    private func clamp(_ r: CGRect, into v: CGRect) -> CGRect {
        var r = r
        r.size.width = min(r.width, v.width)
        r.size.height = min(r.height, v.height)
        r.origin.x = max(v.minX, min(r.minX, v.maxX - r.width))
        r.origin.y = max(v.minY, min(r.minY, v.maxY - r.height))
        return r
    }

    func isRoughly(_ a: CGRect, _ b: CGRect, tol: CGFloat = 12) -> Bool {
        abs(a.minX - b.minX) < tol && abs(a.minY - b.minY) < tol &&
            abs(a.width - b.width) < tol && abs(a.height - b.height) < tol
    }

    // MARK: Keep windows out of the Dock

    private var lastFit: [CFHashCode: Date] = [:]

    /// Every normal, visible window of every regular app (current Space only).
    static func allWindows() -> [AXUIElement] {
        var out: [AXUIElement] = []
        for app in NSWorkspace.shared.runningApplications
        where app.activationPolicy == .regular && !app.isHidden && app.processIdentifier != getpid() {
            let ax = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(ax, 0.25) // never hang on a frozen app
            var v: CFTypeRef?
            guard AXUIElementCopyAttributeValue(ax, kAXWindowsAttribute as CFString, &v) == .success,
                  let wins = v as? [AXUIElement] else { continue }
            for w in wins {
                var sub: CFTypeRef?, mini: CFTypeRef?
                AXUIElementCopyAttributeValue(w, kAXSubroleAttribute as CFString, &sub)
                AXUIElementCopyAttributeValue(w, kAXMinimizedAttribute as CFString, &mini)
                if (sub as? String) == kAXStandardWindowSubrole, (mini as? Bool) != true { out.append(w) }
            }
        }
        return out
    }

    /// If the window reaches into the Dock's strip (where the Dock is now, or where it will be
    /// on that display), shrink/move it so the Dock never covers it. Returns true if it changed.
    @discardableResult
    func fitOutOfDock(_ w: AXUIElement) -> Bool {
        guard let f = AX.frame(w), f.width > 50, f.height > 50, !AX.isFullScreen(w),
              let scr = screen(forAXRect: f) else { return false }
        let u = usable(scr), sf = flipRect(scr.frame)
        var r = f
        // Only touch windows that sit inside the display but poke into the Dock strip;
        // windows the user deliberately pushed off-screen are left alone.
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
        guard !isRoughly(r, f, tol: 1) else { return false }

        // Some apps refuse a size (minimum window sizes). Don't fight them every tick.
        let key = CFHash(w)
        if let t = lastFit[key], Date().timeIntervalSince(t) < 5 { return false }
        lastFit[key] = Date()
        if lastFit.count > 300 { lastFit = lastFit.filter { Date().timeIntervalSince($0.value) < 5 } }

        AX.setFrame(w, r.integral)
        return true
    }

    func fitFocused() {
        guard Settings.reserveDock, AXIsProcessTrusted(), NSEvent.pressedMouseButtons == 0,
              let w = AX.focusedWindow() else { return }
        if fitOutOfDock(w) { remember(w) }
    }

    func fitAll() {
        guard Settings.reserveDock, AXIsProcessTrusted(), NSEvent.pressedMouseButtons == 0 else { return }
        for w in Self.allWindows() { fitOutOfDock(w) }
    }

    func remember(_ w: AXUIElement) {
        trackedWindow = w
        if let f = AX.frame(w) {
            trackedFrame = f
            trackedDisplay = screen(forAXRect: f)?.displayID
        }
    }

    /// Called on a timer. When the focused window lands on a different display after a drag,
    /// rescale it proportionally to that display.
    func tick() {
        guard Settings.autoResize, AXIsProcessTrusted() else { return }
        guard NSEvent.pressedMouseButtons == 0 else { return } // still dragging — wait for drop
        guard let w = AX.focusedWindow(), let f = AX.frame(w) else { trackedWindow = nil; return }
        let scr = screen(forAXRect: f)

        if let tw = trackedWindow, CFEqual(tw, w),
           let prevID = trackedDisplay, let prevFrame = trackedFrame,
           let scr, scr.displayID != prevID,
           let prevScreen = NSScreen.screens.first(where: { $0.displayID == prevID }),
           !AX.isFullScreen(w) {
            let src = usable(prevScreen), dst = usable(scr)
            let target: CGRect
            if isRoughly(prevFrame, src) {
                target = dst // was maximized → maximize on new display
            } else {
                // Scale size by the ratio between displays, keep it centred where it was dropped.
                let sx = dst.width / src.width, sy = dst.height / src.height
                let size = CGSize(width: prevFrame.width * sx, height: prevFrame.height * sy)
                target = clamp(CGRect(x: f.midX - size.width / 2, y: f.midY - size.height / 2,
                                      width: size.width, height: size.height), into: dst)
            }
            AX.setFrame(w, target.integral)
            remember(w)
            return
        }
        trackedWindow = w
        trackedFrame = f
        trackedDisplay = scr?.displayID
    }
}
