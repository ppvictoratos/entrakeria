import CoreGraphics
import Testing
@testable import Entrakeria

@Suite("Tetrad geometry")
struct TetradGeometryTests {
    private let unit: CGFloat = 10
    private let centerY: CGFloat = 100

    @Test("Day 0's diamond: top, right, bottom, left around its center")
    func firstDiamond() {
        let v = TetradGeometry.vertices(forDay: 0, unit: unit, centerY: centerY)
        #expect(v == [CGPoint(x: 10, y: 93), CGPoint(x: 17, y: 100),
                      CGPoint(x: 10, y: 107), CGPoint(x: 3, y: 100)])
    }

    @Test("Each day sits two units to the right of the one before")
    func daysAreSpacedEvenly() {
        for day in 0..<5 {
            let here = TetradGeometry.vertices(forDay: day, unit: unit, centerY: centerY)[0]
            let next = TetradGeometry.vertices(forDay: day + 1, unit: unit, centerY: centerY)[0]
            #expect(next.x - here.x == 2 * unit)
            #expect(next.y == here.y)
        }
    }

    @Test("vertex(day:corner:) picks the matching corner")
    func singleVertex() {
        for corner in 0..<4 {
            #expect(TetradGeometry.vertex(day: 2, corner: corner, unit: unit, centerY: centerY)
                    == TetradGeometry.vertices(forDay: 2, unit: unit, centerY: centerY)[corner])
        }
    }

    @Test("The ribbon ends back on the last diamond's top corner")
    func ribbonEnd() {
        let path = TetradGeometry.ribbonPath(days: 3, unit: unit, centerY: centerY)
        #expect(path.currentPoint == TetradGeometry.vertices(forDay: 2, unit: unit, centerY: centerY)[0])
    }

    @Test("The tracer starts at the first top corner and ends where the ribbon does")
    func tracerEndpoints() {
        let start = TetradGeometry.point(atProgress: 0, days: 2, unit: unit, centerY: centerY)
        #expect(start == TetradGeometry.vertex(day: 0, corner: 0, unit: unit, centerY: centerY))

        let end = TetradGeometry.point(atProgress: 1, days: 2, unit: unit, centerY: centerY)
        #expect(end == TetradGeometry.vertex(day: 1, corner: 0, unit: unit, centerY: centerY))
    }

    @Test("Quarter steps land on each corner of a one-day ribbon", arguments: 0..<4)
    func tracerHitsEachCorner(corner: Int) {
        let p = TetradGeometry.point(atProgress: CGFloat(corner) / 4, days: 1, unit: unit, centerY: centerY)
        #expect(p == TetradGeometry.vertex(day: 0, corner: corner, unit: unit, centerY: centerY))
    }

    @Test("Halfway along the first side is halfway between its two corners")
    func tracerMidpoint() {
        let p = TetradGeometry.point(atProgress: 0.125, days: 1, unit: unit, centerY: centerY)
        let a = TetradGeometry.vertex(day: 0, corner: 0, unit: unit, centerY: centerY)
        let b = TetradGeometry.vertex(day: 0, corner: 1, unit: unit, centerY: centerY)
        #expect(abs(p.x - (a.x + b.x) / 2) < 0.0001)
        #expect(abs(p.y - (a.y + b.y) / 2) < 0.0001)
    }
}
