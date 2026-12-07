import CoreGraphics
import Testing
@testable import DualDockCore

/// A 1920×1080 display in Cocoa coordinates (y up).
private let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)

@Suite("Snap zones")
struct SnapZonesTests {
    @Test(arguments: [
        (CGPoint(x: 0, y: 540), WindowAction.leftHalf),
        (CGPoint(x: 1919, y: 540), .rightHalf),
        (CGPoint(x: 960, y: 1079), .maximize),
        (CGPoint(x: 0, y: 1079), .topLeft),
        (CGPoint(x: 1919, y: 1079), .topRight),
        (CGPoint(x: 0, y: 0), .bottomLeft),
        (CGPoint(x: 1919, y: 0), .bottomRight),
        (CGPoint(x: 400, y: 0), .firstThird),
        (CGPoint(x: 960, y: 0), .centerThird),
        (CGPoint(x: 1500, y: 0), .lastThird),
    ])
    func edgesAndCornersMapToLayouts(_ point: CGPoint, _ expected: WindowAction) {
        #expect(SnapZones.action(at: point, screen: screen) == expected)
    }

    @Test func cornerBandExtendsAlongTheEdges() {
        #expect(SnapZones.action(at: CGPoint(x: 0, y: 1000), screen: screen) == .topLeft)
        #expect(SnapZones.action(at: CGPoint(x: 100, y: 1079), screen: screen) == .topLeft)
    }

    @Test func middleOfTheScreenIsNotASnapZone() {
        #expect(SnapZones.action(at: CGPoint(x: 960, y: 540), screen: screen) == nil)
        #expect(SnapZones.action(at: CGPoint(x: 20, y: 540), screen: screen) == nil)
    }

    @Test func worksOnDisplaysWithNegativeOrigins() {
        let left = CGRect(x: -1920, y: -90, width: 1920, height: 1080)
        #expect(SnapZones.action(at: CGPoint(x: -1920, y: 400), screen: left) == .leftHalf)
    }
}
