import CoreGraphics

/// Rectangle-style snap areas: where on a display the pointer must be, while dragging a window,
/// for each layout. Cocoa coordinates (y up).
///
///     ┌─TL──────── maximize ────────TR─┐
///     │                                │
///   left                             right
///   half                              half
///     │                                │
///     └─BL── first │ center │ last ─BR─┘
///                  thirds
public enum SnapZones {
    public static let edgeMargin: CGFloat = 5
    public static let cornerSize: CGFloat = 120

    /// `p` is the pointer, `f` the frame of the display it is on.
    public static func action(at p: CGPoint, screen f: CGRect) -> WindowAction? {
        let m = edgeMargin, c = cornerSize
        let nearL = p.x <= f.minX + m, nearR = p.x >= f.maxX - m - 1
        let nearT = p.y >= f.maxY - m - 1, nearB = p.y <= f.minY + m
        let inTopBand = p.y >= f.maxY - c, inBottomBand = p.y <= f.minY + c
        let inLeftBand = p.x <= f.minX + c, inRightBand = p.x >= f.maxX - c

        if nearL && inTopBand || nearT && inLeftBand { return .topLeft }
        if nearR && inTopBand || nearT && inRightBand { return .topRight }
        if nearL && inBottomBand || nearB && inLeftBand { return .bottomLeft }
        if nearR && inBottomBand || nearB && inRightBand { return .bottomRight }
        if nearL { return .leftHalf }
        if nearR { return .rightHalf }
        if nearT { return .maximize }
        if nearB {
            let third = f.width / 3
            if p.x < f.minX + third { return .firstThird }
            if p.x > f.maxX - third { return .lastThird }
            return .centerThird
        }
        return nil
    }
}
