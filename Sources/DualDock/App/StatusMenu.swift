import Cocoa
import DualDockCore

/// The menu bar menu. Rebuilt every time it opens so it always reflects current displays and settings.
final class StatusMenu: NSObject, NSMenuDelegate {
    private let switcher: DockSwitcher
    private let windows: WindowManager
    private let dockGuard: DockGuard

    let menu = NSMenu()

    init(switcher: DockSwitcher, windows: WindowManager, dockGuard: DockGuard) {
        self.switcher = switcher
        self.windows = windows
        self.dockGuard = dockGuard
        super.init()
        menu.delegate = self
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        addStatusSection()
        addDisplaySection()
        addWindowSection()
        addAppSection()
    }

    // MARK: Sections

    private func addStatusSection() {
        let dock = switcher.dock
        menu.addItem(disabledItem("Dock: \(dock.lastApplied?.title ?? "?")" + (dock.lastError != nil ? "  ⚠︎ using fallback" : "")))
        menu.addItem(.separator())

        menu.addItem(item("Per-display Dock Enabled", #selector(toggleEnabled), checked: Settings.enabled))
        menu.addItem(submenu("Dock Follows", [
            item("Mouse Pointer", #selector(followMouse), checked: Settings.followMode == .mouse),
            item("Focused Window", #selector(followWindow), checked: Settings.followMode == .window),
        ]))
        menu.addItem(.separator())
    }

    private func addDisplaySection() {
        menu.addItem(disabledItem("Dock position per display"))
        for (i, s) in NSScreen.screens.enumerated() {
            let edge = Settings.edge(for: s)
            var items = DockEdge.allCases.map { e -> NSMenuItem in
                let it = item(e.title, #selector(setEdge(_:)), checked: edge == e)
                it.representedObject = (s.displayUUID, e.rawValue)
                return it
            }
            items.append(.separator())
            let none = item("Don't Change", #selector(setEdge(_:)), checked: edge == nil)
            none.representedObject = (s.displayUUID, "")
            items.append(none)

            let title = "\(i + 1). \(s.localizedName)\(s.isMain ? " (main)" : "")  —  \(edge?.title ?? "No change")"
            menu.addItem(submenu(title, items))
        }
        if NSScreen.screens.count < 2 {
            menu.addItem(disabledItem("   (connect a second display to switch)"))
        }
        menu.addItem(.separator())
    }

    private func addWindowSection() {
        menu.addItem(item("Auto-resize Windows Moved to Another Display", #selector(toggleAutoResize),
                          checked: Settings.autoResize))
        menu.addItem(item("Snap Windows by Dragging to Screen Edges", #selector(toggleSnapOnDrag),
                          checked: Settings.snapOnDrag))
        menu.addItem(item("Never Let the Dock Cover Windows", #selector(toggleReserveDock),
                          checked: Settings.reserveDock))
        menu.addItem(submenu("Window Snapping", WindowAction.allCases.map { a in
            let it = item("\(a.title)\t\(a.shortcut.label)", #selector(runWindowAction(_:)))
            it.representedObject = a.rawValue
            return it
        }))
        menu.addItem(.separator())
    }

    private func addAppSection() {
        if !AXIsProcessTrusted() {
            menu.addItem(item("⚠︎ Grant Accessibility Permission…", #selector(openAccessibility)))
        }
        if switcher.dock.lastError != nil {
            menu.addItem(item("⚠︎ Grant Automation Permission (System Events)…", #selector(openAutomation)))
        }
        menu.addItem(item("Launch at Login", #selector(toggleLogin), checked: LoginItem.isEnabled))
        menu.addItem(item("Quit DualDock", #selector(quit), key: "q"))
    }

    // MARK: Builders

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

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sub = NSMenu()
        items.forEach(sub.addItem)
        it.submenu = sub
        return it
    }

    // MARK: Actions

    @objc private func toggleEnabled() { Settings.enabled.toggle(); switcher.reapplyNow() }
    @objc private func followMouse() { Settings.followMode = .mouse; switcher.reapplyNow() }
    @objc private func followWindow() {
        Settings.followMode = .window
        if !AXIsProcessTrusted() { Permissions.promptAccessibility() }
        switcher.reapplyNow()
    }

    @objc private func setEdge(_ sender: NSMenuItem) {
        guard let (uuid, raw) = sender.representedObject as? (String, String),
              let s = NSScreen.screens.first(where: { $0.displayUUID == uuid }) else { return }
        Settings.setEdge(DockEdge(rawValue: raw), for: s)
        switcher.reapplyNow()
    }

    @objc private func toggleAutoResize() {
        Settings.autoResize.toggle()
        if Settings.autoResize, !AXIsProcessTrusted() { Permissions.promptAccessibility() }
    }
    @objc private func toggleSnapOnDrag() {
        Settings.snapOnDrag.toggle()
        if Settings.snapOnDrag, !AXIsProcessTrusted() { Permissions.promptAccessibility() }
    }
    @objc private func toggleReserveDock() {
        Settings.reserveDock.toggle()
        if Settings.reserveDock { dockGuard.fitAllSoon() }
    }

    @objc private func runWindowAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let a = WindowAction(rawValue: raw) else { return }
        // Let the menu close so the previously focused app's window is the target.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [windows] in windows.perform(a) }
    }

    @objc private func openAccessibility() {
        Permissions.promptAccessibility()
        Permissions.openPane("Privacy_Accessibility")
    }
    @objc private func openAutomation() { Permissions.openPane("Privacy_Automation") }
    @objc private func toggleLogin() { LoginItem.toggle() }
    @objc private func quit() { NSApp.terminate(nil) }
}
