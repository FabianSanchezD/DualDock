import Cocoa
import DualDockCore

/// Creates the components, wires them together and drives them from one timer.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let switcher = DockSwitcher()
    private let windows = WindowManager()
    private let autoResizer = AutoResizer()
    private let dockGuard = DockGuard()
    private lazy var snapper = DragSnapper(wm: windows)
    private lazy var statusMenu = StatusMenu(switcher: switcher, windows: windows, dockGuard: dockGuard)

    private var statusItem: NSStatusItem!
    private var tickCount = 0

    func applicationDidFinishLaunching(_ note: Notification) {
        setUpStatusItem()
        wireComponents()
        registerShortcuts()

        if !AXIsProcessTrusted() { Permissions.promptAccessibility() }
        snapper.start()
        DockMetrics.measure()
        dockGuard.fitAllSoon()

        // Poll ~6x/sec: cheap, and far simpler than per-app Accessibility observers.
        Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in self?.tick() }

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.switcher.invalidate() // monitors plugged/unplugged/rearranged
        }
    }

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let img = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "DualDock") {
            img.isTemplate = true
            statusItem.button?.image = img
        } else {
            statusItem.button?.title = "DD"
        }
        statusItem.menu = statusMenu.menu
    }

    private func wireComponents() {
        // Anything DualDock moves becomes the auto-resizer's new baseline (so it isn't "re-dropped").
        windows.onWindowMoved = { [autoResizer] w in autoResizer.remember(w) }
        dockGuard.onWindowMoved = { [autoResizer] w in autoResizer.remember(w) }
        // When the Dock arrives on a display, clear its strip.
        switcher.onDockMoved = { [dockGuard] in dockGuard.fitAllSoon() }
    }

    private func registerShortcuts() {
        for action in WindowAction.allCases {
            HotKeys.shared.register(action.shortcut) { [windows] in windows.perform(action) }
        }
    }

    private func tick() {
        DockMetrics.measure()
        autoResizer.tick()
        dockGuard.fitFocused()
        tickCount += 1
        if tickCount % 20 == 0 { dockGuard.fitAll() } // every ~3s, catch background windows too
        switcher.tick()
    }
}
