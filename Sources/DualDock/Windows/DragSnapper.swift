import Cocoa
import DualDockCore

/// Rectangle-style drag-to-snap: drag a window to a screen edge or corner, see a preview, release to snap.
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
            wm.unsnapForDrag(w, startFrame: sf, pointerX: mouse.x)
        }

        if let scr = NSScreen.containing(mouse), let action = SnapZones.action(at: mouse, screen: scr.frame),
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
}
