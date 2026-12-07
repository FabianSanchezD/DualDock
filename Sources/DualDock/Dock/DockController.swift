import Foundation
import DualDockCore

/// Moves the Dock live via System Events (falls back to `defaults` + restarting the Dock).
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
