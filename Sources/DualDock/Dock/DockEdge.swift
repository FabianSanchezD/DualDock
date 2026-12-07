/// Screen edge the Dock can sit on (macOS doesn't allow the top).
enum DockEdge: String, CaseIterable {
    case left, bottom, right

    var title: String { rawValue.capitalized }
}
