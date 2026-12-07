import Cocoa
import ServiceManagement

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
