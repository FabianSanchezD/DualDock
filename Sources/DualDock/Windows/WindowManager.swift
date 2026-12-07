import Cocoa
import DualDockCore

/// Applies layouts to windows and remembers each window's pre-snap frame, so it can be restored
/// (⌃⌥⌫) or returned to its original size when dragged away.
final class WindowManager {
    /// Called whenever DualDock moves a window, so other components can update their tracking.
    var onWindowMoved: ((AXUIElement) -> Void)?

    private struct Snap {
        let window: AXUIElement
        let original: CGRect
        var snapped: CGRect
    }
    private var snaps: [Snap] = []

    /// Target frame (AX coordinates) for `action` on a window at `f` on screen `scr`.
    func targetRect(_ action: WindowAction, frame f: CGRect, screen scr: NSScreen) -> CGRect? {
        let usable = DockMetrics.usableAX(scr)
        switch action {
        case .nextDisplay, .previousDisplay:
            guard let dst = scr.neighbor(step: action == .nextDisplay ? 1 : -1) else { return nil }
            return Layout.scaled(f, from: usable, to: DockMetrics.usableAX(dst))
        default:
            return Layout.rect(for: action, frame: f, in: usable)
        }
    }

    /// Applies `action` to the focused window.
    func perform(_ action: WindowAction) {
        guard AXIsProcessTrusted() else { Permissions.promptAccessibility(); return }
        guard let w = AX.focusedWindow(), let f = AX.frame(w), let scr = screen(forAXRect: f) else {
            NSSound.beep(); return
        }
        if action == .restore {
            guard let i = snaps.firstIndex(where: { CFEqual($0.window, w) }) else { NSSound.beep(); return }
            AX.setFrame(w, snaps[i].original)
            snaps.remove(at: i)
            onWindowMoved?(w)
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
            if Layout.isRoughly(f, snaps[i].snapped) {
                snaps[i].snapped = t
            } else {
                snaps[i] = Snap(window: w, original: f, snapped: t)
            }
        } else {
            snaps.append(Snap(window: w, original: f, snapped: t))
            if snaps.count > 100 { snaps.removeFirst() }
        }
        AX.setFrame(w, t)
        onWindowMoved?(w)
    }

    /// Rectangle behaviour: when you start dragging a window we snapped, it goes back to its
    /// original size, keeping the same spot under the pointer.
    func unsnapForDrag(_ w: AXUIElement, startFrame f: CGRect, pointerX: CGFloat) {
        guard let i = snaps.firstIndex(where: { CFEqual($0.window, w) }),
              Layout.isRoughly(f, snaps[i].snapped) else { return }
        let original = snaps.remove(at: i).original
        guard let cur = AX.frame(w) else { return }
        AX.setFrame(w, Layout.unsnapped(current: cur, originalSize: original.size, pointerX: pointerX))
    }
}
