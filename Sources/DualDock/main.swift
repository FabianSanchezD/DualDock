// DualDock — per-display Dock position + Rectangle-style window snapping.
// A tiny menu bar app. Build with ./build.sh

import Cocoa
import ApplicationServices
import Carbon.HIToolbox
import ServiceManagement

// MARK: - Settings

enum DockEdge: String, CaseIterable {
    case left, bottom, right
    var title: String { rawValue.capitalized }
}

enum FollowMode: String {
    case mouse, window
}

enum Settings {
    static let d = UserDefaults.standard

    static var enabled: Bool {
        get { d.object(forKey: "enabled") as? Bool ?? true }
        set { d.set(newValue, forKey: "enabled") }
    }
    static var followMode: FollowMode {
        get { FollowMode(rawValue: d.string(forKey: "followMode") ?? "") ?? .mouse }
        set { d.set(newValue.rawValue, forKey: "followMode") }
    }
    static var autoResize: Bool {
        get { d.object(forKey: "autoResize") as? Bool ?? true }
        set { d.set(newValue, forKey: "autoResize") }
    }
    static var snapOnDrag: Bool {
        get { d.object(forKey: "snapOnDrag") as? Bool ?? true }
        set { d.set(newValue, forKey: "snapOnDrag") }
    }
    /// Keep each display's configured Dock edge clear when snapping/maximizing, even if the Dock
    /// is currently on another display.
    static var reserveDock: Bool {
        get { d.object(forKey: "reserveDock") as? Bool ?? true }
        set { d.set(newValue, forKey: "reserveDock") }
    }
    static func edge(for screen: NSScreen) -> DockEdge? {
        DockEdge(rawValue: d.string(forKey: "edge.\(screen.displayUUID)") ?? "")
    }
    static func setEdge(_ edge: DockEdge?, for screen: NSScreen) {
        let key = "edge.\(screen.displayUUID)"
        if let edge { d.set(edge.rawValue, forKey: key) } else { d.removeObject(forKey: key) }
    }
}

// MARK: - Screen helpers

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
    /// Stable across reboots/reconnects (unlike the numeric display ID).
    var displayUUID: String {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else {
            return "\(displayID)"
        }
        return CFUUIDCreateString(nil, uuid) as String
    }
    var isMain: Bool { self == NSScreen.screens.first }

    static func containing(_ point: NSPoint) -> NSScreen? {
        screens.first { NSMouseInRect(point, $0.frame, false) }
    }
}

/// Accessibility uses top-left origin coordinates; Cocoa uses bottom-left. Same transform both ways.
func flipRect(_ r: CGRect) -> CGRect {
    let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
    return CGRect(x: r.minX, y: primaryHeight - r.maxY, width: r.width, height: r.height)
}

/// Screen with the largest overlap with a rect given in AX (top-left) coordinates.
func screen(forAXRect r: CGRect) -> NSScreen? {
    let cocoa = flipRect(r)
    var best: NSScreen?
    var bestArea: CGFloat = 0
    for s in NSScreen.screens {
        let i = s.frame.intersection(cocoa)
        let area = i.isNull ? 0 : i.width * i.height
        if area > bestArea { bestArea = area; best = s }
    }
    return best ?? NSScreen.containing(NSPoint(x: cocoa.midX, y: cocoa.midY))
}

// MARK: - Dock control

final class DockController {
    private(set) var lastApplied: DockEdge?
    private(set) var lastError: String?

    init() { lastApplied = Self.systemEdge() }

    static func systemEdge() -> DockEdge? {
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        let v = CFPreferencesCopyAppValue("orientation" as CFString, "com.apple.dock" as CFString) as? String
        return DockEdge(rawValue: v ?? "bottom")
    }

    func apply(_ edge: DockEdge, force: Bool = false) {
        if !force, lastApplied == edge { return }
        // System Events changes the Dock live, without restarting it.
        let src = "tell application \"System Events\" to tell dock preferences to set screen edge to \(edge.rawValue)"
        var err: NSDictionary?
        NSAppleScript(source: src)?.executeAndReturnError(&err)
        if let err {
            lastError = (err[NSAppleScript.errorMessage] as? String) ?? "AppleScript error"
            NSLog("DualDock: AppleScript failed (\(lastError!)); falling back to defaults + killall Dock")
            // Fallback: slower and makes the Dock flash, but needs no Automation permission.
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = ["-c", "defaults write com.apple.dock orientation -string \(edge.rawValue) && killall Dock"]
            try? p.run()
        } else {
            lastError = nil
        }
        lastApplied = edge
    }
}

// MARK: - Window management (Accessibility)

enum WindowAction: String, CaseIterable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case firstThird, centerThird, lastThird, firstTwoThirds, lastTwoThirds
    case maximize, maximizeHeight, center, restore
    case nextDisplay, previousDisplay

    var title: String {
        switch self {
        case .leftHalf: return "Left Half"
        case .rightHalf: return "Right Half"
        case .topHalf: return "Top Half"
        case .bottomHalf: return "Bottom Half"
        case .topLeft: return "Top Left Quarter"
        case .topRight: return "Top Right Quarter"
        case .bottomLeft: return "Bottom Left Quarter"
        case .bottomRight: return "Bottom Right Quarter"
        case .firstThird: return "First Third"
        case .centerThird: return "Center Third"
        case .lastThird: return "Last Third"
        case .firstTwoThirds: return "First Two Thirds"
        case .lastTwoThirds: return "Last Two Thirds"
        case .maximize: return "Maximize"
        case .maximizeHeight: return "Maximize Height"
        case .center: return "Center"
        case .restore: return "Restore"
        case .nextDisplay: return "Next Display (auto-resize)"
        case .previousDisplay: return "Previous Display (auto-resize)"
        }
    }

    /// Same default shortcuts as Rectangle.
    var hotKey: (key: Int, mods: Int, label: String) {
        let co = controlKey | optionKey
        switch self {
        case .leftHalf: return (kVK_LeftArrow, co, "⌃⌥←")
        case .rightHalf: return (kVK_RightArrow, co, "⌃⌥→")
        case .topHalf: return (kVK_UpArrow, co, "⌃⌥↑")
        case .bottomHalf: return (kVK_DownArrow, co, "⌃⌥↓")
        case .topLeft: return (kVK_ANSI_U, co, "⌃⌥U")
        case .topRight: return (kVK_ANSI_I, co, "⌃⌥I")
        case .bottomLeft: return (kVK_ANSI_J, co, "⌃⌥J")
        case .bottomRight: return (kVK_ANSI_K, co, "⌃⌥K")
        case .firstThird: return (kVK_ANSI_D, co, "⌃⌥D")
        case .centerThird: return (kVK_ANSI_F, co, "⌃⌥F")
        case .lastThird: return (kVK_ANSI_G, co, "⌃⌥G")
        case .firstTwoThirds: return (kVK_ANSI_E, co, "⌃⌥E")
        case .lastTwoThirds: return (kVK_ANSI_T, co, "⌃⌥T")
        case .maximize: return (kVK_Return, co, "⌃⌥↩")
        case .maximizeHeight: return (kVK_UpArrow, co | shiftKey, "⌃⌥⇧↑")
        case .center: return (kVK_ANSI_C, co, "⌃⌥C")
        case .restore: return (kVK_Delete, co, "⌃⌥⌫")
        case .nextDisplay: return (kVK_RightArrow, co | cmdKey, "⌃⌥⌘→")
        case .previousDisplay: return (kVK_LeftArrow, co | cmdKey, "⌃⌥⌘←")
        }
    }
}

enum AX {
    static let systemWide = AXUIElementCreateSystemWide()

    static func focusedWindow() -> AXUIElement? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        return element(axApp, kAXFocusedWindowAttribute)
    }

    /// The window under a point given in Cocoa (bottom-left) screen coordinates.
    static func window(at cocoaPoint: NSPoint) -> AXUIElement? {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        var el: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(cocoaPoint.x),
                                               Float(primaryHeight - cocoaPoint.y), &el) == .success,
              let el else { return nil }
        if role(el) == kAXWindowRole { return el }
        return element(el, kAXWindowAttribute)
    }

    static func element(_ el: AXUIElement, _ attr: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attr as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    static func role(_ el: AXUIElement) -> String? {
        var v: CFTypeRef?
        AXUIElementCopyAttributeValue(el, kAXRoleAttribute as CFString, &v)
        return v as? String
    }

    static func frame(_ w: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?, sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(w, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posRef, let sizeRef else { return nil }
        var p = CGPoint.zero, s = CGSize.zero
        AXValueGetValue(posRef as! AXValue, .cgPoint, &p)
        AXValueGetValue(sizeRef as! AXValue, .cgSize, &s)
        return CGRect(origin: p, size: s)
    }

    static func setFrame(_ w: AXUIElement, _ r: CGRect) {
        var p = r.origin, s = r.size
        guard let pv = AXValueCreate(.cgPoint, &p), let sv = AXValueCreate(.cgSize, &s) else { return }
        // size → position → size: lets the window shrink before moving to a smaller display,
        // then grow once it's there (same trick Rectangle uses).
        AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, sv)
        AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, pv)
        AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, sv)
    }

    static func setSize(_ w: AXUIElement, _ size: CGSize) {
        var s = size
        if let sv = AXValueCreate(.cgSize, &s) { AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, sv) }
    }

    static func isFullScreen(_ w: AXUIElement) -> Bool {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(w, "AXFullScreen" as CFString, &v) == .success else { return false }
        return (v as? Bool) ?? false
    }
}

// MARK: - Dock-aware usable area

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

// MARK: - Window manager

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

// MARK: - Drag-to-snap (Rectangle-style snap areas)

final class SnapPreview {
    private let panel: NSPanel

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]
        let view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.22).cgColor
        view.layer?.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.8).cgColor
        view.layer?.borderWidth = 2
        view.layer?.cornerRadius = 10
        panel.contentView = view
    }

    /// `rect` in AX coordinates.
    func show(_ rect: CGRect) {
        panel.setFrame(flipRect(rect).insetBy(dx: 3, dy: 3), display: true)
        panel.orderFrontRegardless()
    }

    func hide() { panel.orderOut(nil) }
}

final class DragSnapper {
    private let wm: WindowManager
    private let preview = SnapPreview()
    private var monitors: [Any] = []

    private var window: AXUIElement?
    private var startFrame: CGRect?
    private var isMoving = false
    private var checks = 0
    private var target: CGRect?

    init(wm: WindowManager) { self.wm = wm }

    func start() {
        monitors.append(NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in self?.down() } as Any)
        monitors.append(NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDragged) { [weak self] _ in self?.dragged() } as Any)
        monitors.append(NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] _ in self?.up() } as Any)
    }

    private func reset() {
        window = nil; startFrame = nil; isMoving = false; checks = 0; target = nil
        preview.hide()
    }

    private func down() {
        reset()
        guard Settings.snapOnDrag, AXIsProcessTrusted() else { return }
        window = AX.window(at: NSEvent.mouseLocation)
        if let window { startFrame = AX.frame(window) }
    }

    private func dragged() {
        guard let w = window, let sf = startFrame else { return }
        let mouse = NSEvent.mouseLocation

        if !isMoving {
            // Work out whether this drag is moving the window (vs. resizing it or selecting text).
            checks += 1
            guard checks < 80, let f = AX.frame(w) else { window = nil; return }
            if abs(f.width - sf.width) > 1 || abs(f.height - sf.height) > 1 { window = nil; return } // resizing
            guard abs(f.minX - sf.minX) > 1 || abs(f.minY - sf.minY) > 1 else { return }
            isMoving = true
            wm.unsnapForDrag(w, startFrame: sf, mouse: mouse)
        }

        if let action = zone(at: mouse), let scr = NSScreen.containing(mouse),
           let f = AX.frame(w), let r = wm.targetRect(action, frame: f, screen: scr) {
            if target != r { target = r; preview.show(r) }
        } else if target != nil {
            target = nil
            preview.hide()
        }
    }

    private func up() {
        defer { reset() }
        guard isMoving, let w = window, let t = target else { return }
        let f = startFrame ?? AX.frame(w) ?? t
        // Small delay so the OS finishes its own drag handling before we resize.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [wm] in
            wm.apply(t, to: w, previous: f)
        }
    }

    /// Which snap area the pointer is in (Cocoa coordinates), like Rectangle's defaults:
    /// edges → halves, top → maximize, corners → quarters, bottom edge → thirds.
    private func zone(at p: NSPoint) -> WindowAction? {
        guard let s = NSScreen.containing(p) else { return nil }
        let f = s.frame
        let m: CGFloat = 5, corner: CGFloat = 120
        let nearL = p.x <= f.minX + m, nearR = p.x >= f.maxX - m - 1
        let nearT = p.y >= f.maxY - m - 1, nearB = p.y <= f.minY + m
        let inTopBand = p.y >= f.maxY - corner, inBottomBand = p.y <= f.minY + corner
        let inLeftBand = p.x <= f.minX + corner, inRightBand = p.x >= f.maxX - corner

        if nearL && inTopBand || nearT && inLeftBand { return .topLeft }
        if nearR && inTopBand || nearT && inRightBand { return .topRight }
        if nearL && inBottomBand || nearB && inLeftBand { return .bottomLeft }
        if nearR && inBottomBand || nearB && inRightBand { return .bottomRight }
        if nearL { return .leftHalf }
        if nearR { return .rightHalf }
        if nearT { return .maximize }
        if nearB {
            let third = f.width / 3
            if p.x < f.minX + third { return .firstThird }
            if p.x > f.maxX - third { return .lastThird }
            return .centerThird
        }
        return nil
    }
}

// MARK: - Global hotkeys (Carbon — no extra permission needed)

final class HotKeys {
    static let shared = HotKeys()
    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var nextID: UInt32 = 1

    private init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
            HotKeys.shared.handlers[hk.id]?()
            return noErr
        }, 1, &spec, nil, nil)
    }

    func register(key: Int, mods: Int, _ handler: @escaping () -> Void) {
        let id = EventHotKeyID(signature: OSType(0x4444_4B21), id: nextID) // 'DDK!'
        var ref: EventHotKeyRef?
        if RegisterEventHotKey(UInt32(key), UInt32(mods), id, GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
            refs.append(ref)
            handlers[nextID] = handler
        } else {
            NSLog("DualDock: could not register hotkey \(key)/\(mods) (already taken by another app?)")
        }
        nextID += 1
    }
}

// MARK: - Permissions

enum PermissionHelper {
    static func promptAccessibility() {
        let opts = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    }
    static func openPane(_ anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let dock = DockController()
    private let windows = WindowManager()
    private lazy var snapper = DragSnapper(wm: windows)
    private var pendingDisplay: CGDirectDisplayID?
    private var pendingCount = 0
    private var activeDisplay: CGDirectDisplayID?

    func applicationDidFinishLaunching(_ note: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let img = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "DualDock") {
            img.isTemplate = true
            statusItem.button?.image = img
        } else {
            statusItem.button?.title = "DD"
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        for action in WindowAction.allCases {
            let hk = action.hotKey
            HotKeys.shared.register(key: hk.key, mods: hk.mods) { [weak self] in self?.windows.perform(action) }
        }

        if !AXIsProcessTrusted() { PermissionHelper.promptAccessibility() }
        snapper.start()
        DockMetrics.measure()
        fitAllSoon()

        // Poll ~6x/sec: cheap, and far simpler than per-app AX observers.
        Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in self?.tick() }

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.activeDisplay = nil // re-evaluate after monitors are plugged/unplugged
        }
    }

    // MARK: Dock switching

    private func currentTargetScreen() -> NSScreen? {
        if Settings.followMode == .window, AXIsProcessTrusted(),
           let w = AX.focusedWindow(), let f = AX.frame(w), let s = screen(forAXRect: f) {
            return s
        }
        return NSScreen.containing(NSEvent.mouseLocation)
    }

    private var tickCount = 0

    private func tick() {
        DockMetrics.measure()
        windows.tick()
        windows.fitFocused()
        tickCount += 1
        if tickCount % 20 == 0 { windows.fitAll() } // every ~3s, catch background windows too

        guard Settings.enabled, NSScreen.screens.count > 1 else { return }
        guard NSEvent.pressedMouseButtons == 0 else { return } // don't move the Dock mid-drag
        guard let scr = currentTargetScreen() else { return }
        let id = scr.displayID
        if id == activeDisplay { return }

        // Debounce: require the same display on two consecutive ticks (~0.3s) to avoid flicker
        // when the pointer just brushes across a screen edge.
        if pendingDisplay == id { pendingCount += 1 } else { pendingDisplay = id; pendingCount = 1 }
        guard pendingCount >= 2 else { return }

        activeDisplay = id
        if let edge = Settings.edge(for: scr) {
            let changed = dock.lastApplied != edge
            dock.apply(edge)
            if changed { fitAllSoon() }
        }
    }

    private func reapplyNow() {
        activeDisplay = nil
        pendingDisplay = nil
        if let scr = currentTargetScreen(), let edge = Settings.edge(for: scr) {
            dock.apply(edge, force: true)
            fitAllSoon()
            activeDisplay = scr.displayID
        }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let status = "Dock: \(dock.lastApplied?.title ?? "?")" + (dock.lastError != nil ? "  ⚠︎ using fallback" : "")
        menu.addItem(disabledItem(status))
        menu.addItem(.separator())

        menu.addItem(item("Per-display Dock Enabled", #selector(toggleEnabled), checked: Settings.enabled))
        let follow = NSMenuItem(title: "Dock Follows", action: nil, keyEquivalent: "")
        let fm = NSMenu()
        fm.addItem(item("Mouse Pointer", #selector(followMouse), checked: Settings.followMode == .mouse))
        fm.addItem(item("Focused Window", #selector(followWindow), checked: Settings.followMode == .window))
        follow.submenu = fm
        menu.addItem(follow)

        menu.addItem(.separator())
        menu.addItem(disabledItem("Dock position per display"))
        for (i, s) in NSScreen.screens.enumerated() {
            let edge = Settings.edge(for: s)
            let name = "\(i + 1). \(s.localizedName)\(s.isMain ? " (main)" : "")  —  \(edge?.title ?? "No change")"
            let it = NSMenuItem(title: name, action: nil, keyEquivalent: "")
            let sub = NSMenu()
            for e in DockEdge.allCases {
                let ei = item(e.title, #selector(setEdge(_:)), checked: edge == e)
                ei.representedObject = (s.displayUUID, e.rawValue)
                sub.addItem(ei)
            }
            sub.addItem(.separator())
            let none = item("Don't Change", #selector(setEdge(_:)), checked: edge == nil)
            none.representedObject = (s.displayUUID, "")
            sub.addItem(none)
            it.submenu = sub
            menu.addItem(it)
        }
        if NSScreen.screens.count < 2 {
            menu.addItem(disabledItem("   (connect a second display to switch)"))
        }

        menu.addItem(.separator())
        menu.addItem(item("Auto-resize Windows Moved to Another Display", #selector(toggleAutoResize),
                          checked: Settings.autoResize))
        menu.addItem(item("Snap Windows by Dragging to Screen Edges", #selector(toggleSnapOnDrag),
                          checked: Settings.snapOnDrag))
        menu.addItem(item("Never Let the Dock Cover Windows", #selector(toggleReserveDock),
                          checked: Settings.reserveDock))
        let wItem = NSMenuItem(title: "Window Snapping", action: nil, keyEquivalent: "")
        let wm = NSMenu()
        for a in WindowAction.allCases {
            let it = item("\(a.title)\t\(a.hotKey.label)", #selector(runWindowAction(_:)))
            it.representedObject = a.rawValue
            wm.addItem(it)
        }
        wItem.submenu = wm
        menu.addItem(wItem)

        menu.addItem(.separator())
        if !AXIsProcessTrusted() {
            menu.addItem(item("⚠︎ Grant Accessibility Permission…", #selector(openAccessibility)))
        }
        if dock.lastError != nil {
            menu.addItem(item("⚠︎ Grant Automation Permission (System Events)…", #selector(openAutomation)))
        }
        menu.addItem(item("Launch at Login", #selector(toggleLogin), checked: SMAppService.mainApp.status == .enabled))
        menu.addItem(item("Quit DualDock", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ sel: Selector, checked: Bool = false, key: String = "") -> NSMenuItem {
        let it = NSMenuItem(title: title, action: sel, keyEquivalent: key)
        it.target = self
        it.state = checked ? .on : .off
        return it
    }

    private func disabledItem(_ title: String) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        it.isEnabled = false
        return it
    }

    @objc private func toggleEnabled() { Settings.enabled.toggle(); reapplyNow() }
    @objc private func followMouse() { Settings.followMode = .mouse; reapplyNow() }
    @objc private func followWindow() {
        Settings.followMode = .window
        if !AXIsProcessTrusted() { PermissionHelper.promptAccessibility() }
        reapplyNow()
    }
    @objc private func toggleAutoResize() {
        Settings.autoResize.toggle()
        if Settings.autoResize, !AXIsProcessTrusted() { PermissionHelper.promptAccessibility() }
    }

    @objc private func toggleSnapOnDrag() {
        Settings.snapOnDrag.toggle()
        if Settings.snapOnDrag, !AXIsProcessTrusted() { PermissionHelper.promptAccessibility() }
    }
    @objc private func toggleReserveDock() {
        Settings.reserveDock.toggle()
        if Settings.reserveDock { fitAllSoon() }
    }

    /// After the Dock moves, wait for its animation so the measured size is current, then fit windows.
    private func fitAllSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            DockMetrics.measure()
            self?.windows.fitAll()
        }
    }

    @objc private func setEdge(_ sender: NSMenuItem) {
        guard let (uuid, raw) = sender.representedObject as? (String, String),
              let s = NSScreen.screens.first(where: { $0.displayUUID == uuid }) else { return }
        Settings.setEdge(DockEdge(rawValue: raw), for: s)
        reapplyNow()
    }

    @objc private func runWindowAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let a = WindowAction(rawValue: raw) else { return }
        // Let the menu close so the previously focused app's window is the target.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.windows.perform(a) }
    }

    @objc private func openAccessibility() {
        PermissionHelper.promptAccessibility()
        PermissionHelper.openPane("Privacy_Accessibility")
    }
    @objc private func openAutomation() { PermissionHelper.openPane("Privacy_Automation") }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            let a = NSAlert()
            a.messageText = "Couldn't change Launch at Login"
            a.informativeText = "\(error.localizedDescription)\n\nMove DualDock.app to /Applications and try again."
            a.runModal()
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
