import Cocoa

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

extension NSScreen {
    /// The display `step` places to the right (+1) or left (-1), wrapping around.
    func neighbor(step: Int) -> NSScreen? {
        let screens = NSScreen.screens.sorted {
            $0.frame.minX != $1.frame.minX ? $0.frame.minX < $1.frame.minX : $0.frame.minY < $1.frame.minY
        }
        guard screens.count > 1, let i = screens.firstIndex(of: self) else { return nil }
        return screens[(i + step + screens.count) % screens.count]
    }
}
