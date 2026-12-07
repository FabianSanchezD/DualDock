import Cocoa
import DualDockCore

/// Watches the focused window; when it's dropped on a different display, rescales it to fit
/// that display (a maximized window stays maximized).
final class AutoResizer {
    private var trackedWindow: AXUIElement?
    private var trackedDisplay: CGDirectDisplayID?
    private var trackedFrame: CGRect?

    /// Record a window's current position as the new baseline (e.g. after DualDock moved it).
    func remember(_ w: AXUIElement) {
        trackedWindow = w
        if let f = AX.frame(w) {
            trackedFrame = f
            trackedDisplay = screen(forAXRect: f)?.displayID
        }
    }

    /// Called on a timer.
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
            let target = Layout.rescaledAfterDrop(previous: prevFrame, dropped: f,
                                                  from: DockMetrics.usableAX(prevScreen),
                                                  to: DockMetrics.usableAX(scr))
            AX.setFrame(w, target.integral)
            remember(w)
            return
        }
        trackedWindow = w
        trackedFrame = f
        trackedDisplay = scr?.displayID
    }
}
