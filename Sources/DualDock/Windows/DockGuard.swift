import Cocoa
import DualDockCore

/// Keeps every window out of the Dock's strip — where the Dock is now, and where it will appear
/// on each display — so the Dock never covers a window when it moves there.
final class DockGuard {
    /// Called when the guard moves the focused window.
    var onWindowMoved: ((AXUIElement) -> Void)?

    /// Last time we adjusted each window; apps with a minimum size would otherwise be fought every tick.
    private var lastFit: [CFHashCode: Date] = [:]

    private var isActive: Bool {
        Settings.reserveDock && AXIsProcessTrusted() && NSEvent.pressedMouseButtons == 0
    }

    /// Fits one window. Returns true if it was moved/resized.
    @discardableResult
    func fit(_ w: AXUIElement) -> Bool {
        guard let f = AX.frame(w), !AX.isFullScreen(w), let scr = screen(forAXRect: f),
              let r = DockReservation.fit(f, usable: DockMetrics.usableAX(scr), screen: flipRect(scr.frame))
        else { return false }

        let key = CFHash(w)
        if let t = lastFit[key], Date().timeIntervalSince(t) < 5 { return false }
        lastFit[key] = Date()
        if lastFit.count > 300 { lastFit = lastFit.filter { Date().timeIntervalSince($0.value) < 5 } }

        AX.setFrame(w, r.integral)
        return true
    }

    func fitFocused() {
        guard isActive, let w = AX.focusedWindow() else { return }
        if fit(w) { onWindowMoved?(w) }
    }

    func fitAll() {
        guard isActive else { return }
        for w in AX.allStandardWindows() { fit(w) }
    }

    /// After the Dock moves, wait for its animation so the measured size is current, then fit all.
    func fitAllSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            DockMetrics.measure()
            self?.fitAll()
        }
    }
}
