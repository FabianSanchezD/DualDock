import CoreGraphics
import Testing
@testable import DualDockCore

@Suite("Dock reservation")
struct DockReservationTests {
    // Cocoa coordinates (y up): 25 pt menu bar at the top.
    let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let noDock = CGRect(x: 0, y: 0, width: 1920, height: 1055)

    @Test func measuresTheDockFromTheVisibleFrame() {
        let bottomDock = CGRect(x: 0, y: 70, width: 1920, height: 985)
        let leftDock = CGRect(x: 54, y: 0, width: 1866, height: 1055)
        #expect(DockReservation.dockInset(screen: frame, visible: bottomDock) == 70)
        #expect(DockReservation.dockInset(screen: frame, visible: leftDock) == 54)
        #expect(DockReservation.dockInset(screen: frame, visible: noDock) == nil)
    }

    @Test func reservesTheConfiguredEdgeEvenWithoutTheDock() {
        let bottom = DockReservation.usableArea(screen: frame, visible: noDock, edge: .bottom, thickness: 70)
        #expect(bottom == CGRect(x: 0, y: 70, width: 1920, height: 985))

        let left = DockReservation.usableArea(screen: frame, visible: noDock, edge: .left, thickness: 54)
        #expect(left == CGRect(x: 54, y: 0, width: 1866, height: 1055))

        let right = DockReservation.usableArea(screen: frame, visible: noDock, edge: .right, thickness: 54)
        #expect(right == CGRect(x: 0, y: 0, width: 1866, height: 1055))
    }

    @Test func doesNotDoubleCountWhenTheDockIsAlreadyThere() {
        let visibleWithDock = CGRect(x: 0, y: 70, width: 1920, height: 985)
        let r = DockReservation.usableArea(screen: frame, visible: visibleWithDock, edge: .bottom, thickness: 70)
        #expect(r == visibleWithDock)
    }

    // Accessibility coordinates (y down) for `fit`.
    let screenAX = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let usableBottomDockAX = CGRect(x: 0, y: 25, width: 1920, height: 985) // Dock strip: y 1010…1080

    @Test func shrinksAFullScreenWindowAboveTheDock() {
        let full = CGRect(x: 0, y: 25, width: 1920, height: 1055)
        let r = DockReservation.fit(full, usable: usableBottomDockAX, screen: screenAX)
        #expect(r == usableBottomDockAX)
    }

    @Test func slidesSmallWindowsUpInsteadOfShrinking() {
        let small = CGRect(x: 200, y: 700, width: 600, height: 340) // bottom at 1040, inside the strip
        let r = DockReservation.fit(small, usable: usableBottomDockAX, screen: screenAX)!
        #expect(r.size == small.size)
        #expect(r.maxY == usableBottomDockAX.maxY)
    }

    @Test func leavesWindowsClearOfTheDockAlone() {
        let ok = CGRect(x: 200, y: 100, width: 600, height: 400)
        #expect(DockReservation.fit(ok, usable: usableBottomDockAX, screen: screenAX) == nil)
    }

    @Test func leavesWindowsPushedOffScreenAlone() {
        let offScreen = CGRect(x: 200, y: 900, width: 600, height: 400) // bottom at 1300 > screen
        #expect(DockReservation.fit(offScreen, usable: usableBottomDockAX, screen: screenAX) == nil)
    }

    @Test func pushesWindowsOutOfALeftDock() {
        let usableLeftDock = CGRect(x: 54, y: 25, width: 1866, height: 1055)
        let r = DockReservation.fit(CGRect(x: 0, y: 25, width: 1920, height: 1055),
                                    usable: usableLeftDock, screen: screenAX)
        #expect(r == usableLeftDock)
    }
}
