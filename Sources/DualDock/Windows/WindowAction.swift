import Carbon.HIToolbox

enum WindowAction: String, CaseIterable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case firstThird, centerThird, lastThird, firstTwoThirds, lastTwoThirds
    case maximize, maximizeHeight, center, restore
    case nextDisplay, previousDisplay

    var title: String {
        switch self {
        case .leftHalf: return "Left Half"
        case .rightHalf: return "Right Half"
        case .topHalf: return "Top Half"
        case .bottomHalf: return "Bottom Half"
        case .topLeft: return "Top Left Quarter"
        case .topRight: return "Top Right Quarter"
        case .bottomLeft: return "Bottom Left Quarter"
        case .bottomRight: return "Bottom Right Quarter"
        case .firstThird: return "First Third"
        case .centerThird: return "Center Third"
        case .lastThird: return "Last Third"
        case .firstTwoThirds: return "First Two Thirds"
        case .lastTwoThirds: return "Last Two Thirds"
        case .maximize: return "Maximize"
        case .maximizeHeight: return "Maximize Height"
        case .center: return "Center"
        case .restore: return "Restore"
        case .nextDisplay: return "Next Display (auto-resize)"
        case .previousDisplay: return "Previous Display (auto-resize)"
        }
    }

    /// Same default shortcuts as Rectangle.
    var hotKey: (key: Int, mods: Int, label: String) {
        let co = controlKey | optionKey
        switch self {
        case .leftHalf: return (kVK_LeftArrow, co, "⌃⌥←")
        case .rightHalf: return (kVK_RightArrow, co, "⌃⌥→")
        case .topHalf: return (kVK_UpArrow, co, "⌃⌥↑")
        case .bottomHalf: return (kVK_DownArrow, co, "⌃⌥↓")
        case .topLeft: return (kVK_ANSI_U, co, "⌃⌥U")
        case .topRight: return (kVK_ANSI_I, co, "⌃⌥I")
        case .bottomLeft: return (kVK_ANSI_J, co, "⌃⌥J")
        case .bottomRight: return (kVK_ANSI_K, co, "⌃⌥K")
        case .firstThird: return (kVK_ANSI_D, co, "⌃⌥D")
        case .centerThird: return (kVK_ANSI_F, co, "⌃⌥F")
        case .lastThird: return (kVK_ANSI_G, co, "⌃⌥G")
        case .firstTwoThirds: return (kVK_ANSI_E, co, "⌃⌥E")
        case .lastTwoThirds: return (kVK_ANSI_T, co, "⌃⌥T")
        case .maximize: return (kVK_Return, co, "⌃⌥↩")
        case .maximizeHeight: return (kVK_UpArrow, co | shiftKey, "⌃⌥⇧↑")
        case .center: return (kVK_ANSI_C, co, "⌃⌥C")
        case .restore: return (kVK_Delete, co, "⌃⌥⌫")
        case .nextDisplay: return (kVK_RightArrow, co | cmdKey, "⌃⌥⌘→")
        case .previousDisplay: return (kVK_LeftArrow, co | cmdKey, "⌃⌥⌘←")
        }
    }
}
