/// Screen edge the Dock can sit on (macOS doesn't allow the top).
public enum DockEdge: String, CaseIterable {
    case left, bottom, right

    public var title: String { rawValue.capitalized }
}
