import CoreGraphics
import Testing
@testable import DualDockCore

/// A 1920×1080 display with a 25 pt menu bar, in Accessibility coordinates (y down).
private let area = CGRect(x: 0, y: 25, width: 1920, height: 1055)
private let window = CGRect(x: 100, y: 100, width: 800, height: 600)

@Suite("Layout")
struct LayoutTests {
    @Test func halvesSplitTheAreaExactly() {
        let left = Layout.rect(for: .leftHalf, frame: window, in: area)!
        let right = Layout.rect(for: .rightHalf, frame: window, in: area)!
        #expect(left == CGRect(x: 0, y: 25, width: 960, height: 1055))
        #expect(right == CGRect(x: 960, y: 25, width: 960, height: 1055))
    }

    @Test func quartersSitInTheirCorners() {
        let tl = Layout.rect(for: .topLeft, frame: window, in: area)!
        let br = Layout.rect(for: .bottomRight, frame: window, in: area)!
        #expect(tl.origin == CGPoint(x: area.minX, y: area.minY))
        #expect(br.maxX == area.maxX)
        #expect(br.maxY == area.maxY)
    }

    @Test func maximizeFillsTheUsableArea() {
        #expect(Layout.rect(for: .maximize, frame: window, in: area) == area)
    }

    @Test func thirdsTileLandscapeDisplaysInColumns() {
        let parts: [WindowAction] = [.firstThird, .centerThird, .lastThird]
        let rects = parts.map { Layout.rect(for: $0, frame: window, in: area)! }
        #expect(rects[0].minX == area.minX)
        #expect(rects[0].maxX == rects[1].minX)
        #expect(rects[1].maxX == rects[2].minX)
        #expect(rects[2].maxX == area.maxX)
        #expect(rects.allSatisfy { $0.height == area.height })
    }

    @Test func thirdsTilePortraitDisplaysInRows() {
        let portrait = CGRect(x: 0, y: 0, width: 1080, height: 1920)
        let first = Layout.rect(for: .firstThird, frame: window, in: portrait)!
        let last = Layout.rect(for: .lastThird, frame: window, in: portrait)!
        #expect(first.width == portrait.width)
        #expect(first.minY == 0)
        #expect(last.maxY == portrait.maxY)
    }

    @Test func twoThirdsPlusOneThirdCoverTheArea() {
        let two = Layout.rect(for: .firstTwoThirds, frame: window, in: area)!
        let one = Layout.rect(for: .lastThird, frame: window, in: area)!
        #expect(two.maxX == one.minX)
        #expect(two.width + one.width == area.width)
    }

    @Test func centerKeepsSizeAndCentres() {
        let r = Layout.rect(for: .center, frame: window, in: area)!
        #expect(r.size == window.size)
        #expect(r.midX == area.midX)
        #expect(r.midY == area.midY)
    }

    @Test func centerShrinksWindowsLargerThanTheArea() {
        let huge = CGRect(x: 0, y: 0, width: 4000, height: 3000)
        #expect(Layout.rect(for: .center, frame: huge, in: area) == area)
    }

    @Test func maximizeHeightKeepsHorizontalPosition() {
        let r = Layout.rect(for: .maximizeHeight, frame: window, in: area)!
        #expect(r.minX == window.minX)
        #expect(r.width == window.width)
        #expect(r.minY == area.minY)
        #expect(r.height == area.height)
    }

    @Test(arguments: [WindowAction.restore, .nextDisplay, .previousDisplay])
    func nonLayoutActionsHaveNoFixedRect(_ action: WindowAction) {
        #expect(Layout.rect(for: action, frame: window, in: area) == nil)
    }

    @Test func scalingKeepsMaximizedWindowsMaximized() {
        let small = CGRect(x: 1920, y: 25, width: 1440, height: 875)
        #expect(Layout.scaled(area, from: area, to: small) == small)
    }

    @Test func scalingIsProportional() {
        let dst = CGRect(x: 1920, y: 0, width: 960, height: 540)
        let src = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let r = Layout.scaled(CGRect(x: 480, y: 270, width: 960, height: 540), from: src, to: dst)
        #expect(r == CGRect(x: 2160, y: 135, width: 480, height: 270))
    }

    @Test func droppedWindowIsRescaledAndKeptInside() {
        let src = CGRect(x: 0, y: 0, width: 2000, height: 1000)
        let dst = CGRect(x: 2000, y: 0, width: 1000, height: 500)
        let r = Layout.rescaledAfterDrop(previous: CGRect(x: 0, y: 0, width: 800, height: 400),
                                         dropped: CGRect(x: 2900, y: 400, width: 800, height: 400),
                                         from: src, to: dst)
        #expect(r.size == CGSize(width: 400, height: 200))
        #expect(dst.contains(r))
    }

    @Test func clampShrinksThenSlidesInside() {
        let r = Layout.clamp(CGRect(x: -100, y: 2000, width: 5000, height: 300), into: area)
        #expect(r.width == area.width)
        #expect(area.contains(r))
    }

    @Test func unsnappingKeepsTheGrabPointUnderThePointer() {
        let snapped = CGRect(x: 0, y: 25, width: 960, height: 1055)
        let r = Layout.unsnapped(current: snapped, originalSize: CGSize(width: 480, height: 300), pointerX: 480)
        #expect(r.size == CGSize(width: 480, height: 300))
        #expect(r.minX == 240) // grabbed at 50% → still 50%
        #expect(r.minY == snapped.minY)
    }
}
