import CoreGraphics

/// Pure window-layout math, independent of AppKit so it can be unit tested.
///
/// All rects share one coordinate space with **y growing downward** (the Accessibility API's
/// space): `minY` is the top edge, `maxY` the bottom edge.
public enum Layout {
    /// Frame for `action` on a display whose usable area is `v`, for a window currently at `f`.
    /// Returns nil for actions that aren't a fixed layout (restore, moving between displays).
    public static func rect(for action: WindowAction, frame f: CGRect, in v: CGRect) -> CGRect? {
        let hw = (v.width / 2).rounded(), hh = (v.height / 2).rounded()

        switch action {
        case .leftHalf: return CGRect(x: v.minX, y: v.minY, width: hw, height: v.height)
        case .rightHalf: return CGRect(x: v.maxX - hw, y: v.minY, width: hw, height: v.height)
        case .topHalf: return CGRect(x: v.minX, y: v.minY, width: v.width, height: hh)
        case .bottomHalf: return CGRect(x: v.minX, y: v.maxY - hh, width: v.width, height: hh)
        case .topLeft: return CGRect(x: v.minX, y: v.minY, width: hw, height: hh)
        case .topRight: return CGRect(x: v.maxX - hw, y: v.minY, width: hw, height: hh)
        case .bottomLeft: return CGRect(x: v.minX, y: v.maxY - hh, width: hw, height: hh)
        case .bottomRight: return CGRect(x: v.maxX - hw, y: v.maxY - hh, width: hw, height: hh)
        case .firstThird: return thirds(v, start: 0, count: 1)
        case .centerThird: return thirds(v, start: 1, count: 1)
        case .lastThird: return thirds(v, start: 2, count: 1)
        case .firstTwoThirds: return thirds(v, start: 0, count: 2)
        case .lastTwoThirds: return thirds(v, start: 1, count: 2)
        case .maximize: return v
        case .maximizeHeight: return CGRect(x: f.minX, y: v.minY, width: min(f.width, v.width), height: v.height)
        case .center:
            let w = min(f.width, v.width), h = min(f.height, v.height)
            return CGRect(x: v.midX - w / 2, y: v.midY - h / 2, width: w, height: h)
        case .restore, .nextDisplay, .previousDisplay:
            return nil
        }
    }

    /// Thirds run along the long side of the display (columns on landscape, rows on portrait).
    /// The last segment absorbs rounding so the thirds always fill the area exactly.
    public static func thirds(_ v: CGRect, start: Int, count: Int) -> CGRect {
        let reachesEnd = start + count == 3
        if v.height > v.width {
            let t = (v.height / 3).rounded()
            let y = v.minY + t * CGFloat(start)
            return CGRect(x: v.minX, y: y, width: v.width, height: reachesEnd ? v.maxY - y : t * CGFloat(count))
        }
        let t = (v.width / 3).rounded()
        let x = v.minX + t * CGFloat(start)
        return CGRect(x: x, y: v.minY, width: reachesEnd ? v.maxX - x : t * CGFloat(count), height: v.height)
    }

    /// Maps a frame proportionally from one usable area to another, keeping its relative position
    /// and size. A maximized window stays maximized.
    public static func scaled(_ f: CGRect, from src: CGRect, to dst: CGRect) -> CGRect {
        if isRoughly(f, src) { return dst }
        let sx = dst.width / src.width, sy = dst.height / src.height
        let r = CGRect(x: dst.minX + (f.minX - src.minX) * sx,
                       y: dst.minY + (f.minY - src.minY) * sy,
                       width: f.width * sx, height: f.height * sy)
        return clamp(r, into: dst)
    }

    /// A window that was at `previous` on `src` got dragged and dropped at `dropped` on `dst`:
    /// scale its size by the ratio between the displays, keep it centred where it was dropped.
    public static func rescaledAfterDrop(previous: CGRect, dropped: CGRect, from src: CGRect, to dst: CGRect) -> CGRect {
        if isRoughly(previous, src) { return dst }
        let w = previous.width * dst.width / src.width
        let h = previous.height * dst.height / src.height
        return clamp(CGRect(x: dropped.midX - w / 2, y: dropped.midY - h / 2, width: w, height: h), into: dst)
    }

    /// When a snapped window starts being dragged it goes back to `originalSize`, keeping the
    /// point under the pointer at the same relative spot of the title bar.
    public static func unsnapped(current: CGRect, originalSize: CGSize, pointerX: CGFloat) -> CGRect {
        let rx = (pointerX - current.minX) / max(current.width, 1)
        return CGRect(x: pointerX - rx * originalSize.width, y: current.minY,
                      width: originalSize.width, height: originalSize.height)
    }

    /// Shrinks `r` to fit inside `v`, then slides it fully inside.
    public static func clamp(_ r: CGRect, into v: CGRect) -> CGRect {
        var r = r
        r.size.width = min(r.width, v.width)
        r.size.height = min(r.height, v.height)
        r.origin.x = max(v.minX, min(r.minX, v.maxX - r.width))
        r.origin.y = max(v.minY, min(r.minY, v.maxY - r.height))
        return r
    }

    public static func isRoughly(_ a: CGRect, _ b: CGRect, tolerance tol: CGFloat = 12) -> Bool {
        abs(a.minX - b.minX) < tol && abs(a.minY - b.minY) < tol &&
            abs(a.width - b.width) < tol && abs(a.height - b.height) < tol
    }
}
