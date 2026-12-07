import Cocoa
import DualDockCore

/// What decides which display the Dock should be on.
enum FollowMode: String {
    case mouse, window
}

/// User preferences, persisted in UserDefaults.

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
