import Carbon.HIToolbox
import DualDockCore

/// A global keyboard shortcut (Carbon key code + modifier mask).
struct Shortcut {
    let keyCode: Int
    let modifiers: Int
    let label: String
}

extension WindowAction {
    /// Same defaults as Rectangle: ⌃⌥ + key, ⌃⌥⌘ + ←/→ to move between displays.
    var shortcut: Shortcut {
        let co = controlKey | optionKey
        switch self {
        case .leftHalf: return Shortcut(keyCode: kVK_LeftArrow, modifiers: co, label: "⌃⌥←")
        case .rightHalf: return Shortcut(keyCode: kVK_RightArrow, modifiers: co, label: "⌃⌥→")
        case .topHalf: return Shortcut(keyCode: kVK_UpArrow, modifiers: co, label: "⌃⌥↑")
        case .bottomHalf: return Shortcut(keyCode: kVK_DownArrow, modifiers: co, label: "⌃⌥↓")
        case .topLeft: return Shortcut(keyCode: kVK_ANSI_U, modifiers: co, label: "⌃⌥U")
        case .topRight: return Shortcut(keyCode: kVK_ANSI_I, modifiers: co, label: "⌃⌥I")
        case .bottomLeft: return Shortcut(keyCode: kVK_ANSI_J, modifiers: co, label: "⌃⌥J")
        case .bottomRight: return Shortcut(keyCode: kVK_ANSI_K, modifiers: co, label: "⌃⌥K")
        case .firstThird: return Shortcut(keyCode: kVK_ANSI_D, modifiers: co, label: "⌃⌥D")
        case .centerThird: return Shortcut(keyCode: kVK_ANSI_F, modifiers: co, label: "⌃⌥F")
        case .lastThird: return Shortcut(keyCode: kVK_ANSI_G, modifiers: co, label: "⌃⌥G")
        case .firstTwoThirds: return Shortcut(keyCode: kVK_ANSI_E, modifiers: co, label: "⌃⌥E")
        case .lastTwoThirds: return Shortcut(keyCode: kVK_ANSI_T, modifiers: co, label: "⌃⌥T")
        case .maximize: return Shortcut(keyCode: kVK_Return, modifiers: co, label: "⌃⌥↩")
        case .maximizeHeight: return Shortcut(keyCode: kVK_UpArrow, modifiers: co | shiftKey, label: "⌃⌥⇧↑")
        case .center: return Shortcut(keyCode: kVK_ANSI_C, modifiers: co, label: "⌃⌥C")
        case .restore: return Shortcut(keyCode: kVK_Delete, modifiers: co, label: "⌃⌥⌫")
        case .nextDisplay: return Shortcut(keyCode: kVK_RightArrow, modifiers: co | cmdKey, label: "⌃⌥⌘→")
        case .previousDisplay: return Shortcut(keyCode: kVK_LeftArrow, modifiers: co | cmdKey, label: "⌃⌥⌘←")
        }
    }
}
