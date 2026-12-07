import Carbon.HIToolbox
import Foundation

/// Global hotkeys via Carbon (needs no extra permission).
final class HotKeys {
    static let shared = HotKeys()
    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var nextID: UInt32 = 1

    private init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
            HotKeys.shared.handlers[hk.id]?()
            return noErr
        }, 1, &spec, nil, nil)
    }

    func register(_ shortcut: Shortcut, _ handler: @escaping () -> Void) {
        let key = shortcut.keyCode, mods = shortcut.modifiers
        let id = EventHotKeyID(signature: OSType(0x4444_4B21), id: nextID) // 'DDK!'
        var ref: EventHotKeyRef?
        if RegisterEventHotKey(UInt32(key), UInt32(mods), id, GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
            refs.append(ref)
            handlers[nextID] = handler
        } else {
            NSLog("DualDock: could not register hotkey \(key)/\(mods) (already taken by another app?)")
        }
        nextID += 1
    }
}
