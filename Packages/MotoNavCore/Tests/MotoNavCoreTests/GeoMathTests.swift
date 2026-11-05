import Testing
@testable import MotoNavCore

struct GeoMathTests {
    let a = Coordinate(10.7725, 106.6980)
    let b = Coordinate(10.7798, 106.6990)

    @Test func distance() {
        let d = GeoMath.distance(a, b)
        #expect(d > 800 && d < 840)
        #expect(GeoMath.distance(a, a) == 0)
    }

    @Test func bearing() {
        let brg = GeoMath.bearing(a, b)
        #expect(brg > 5 && brg < 11)
        let back = GeoMath.bearing(b, a)
        #expect(back >= 0 && back < 360)
        #expect(abs(back - (brg + 180)) < 1)
    }

    @Test func projectMidpoint() {
        let start = Coordinate(10.77, 106.70)
        let end = GeoMath.offset(start, north: 200, east: 0)
        let p = GeoMath.offset(start, north: 100, east: 20)
        let r = GeoMath.project(p, start, end)
        #expect(abs(r.t - 0.5) < 0.01)
        #expect(abs(r.distance - 20) < 0.5)
        #expect(GeoMath.distance(r.projected, GeoMath.offset(start, north: 100, east: 0)) < 1)
    }

    @Test func projectClamped() {
        let start = Coordinate(10.77, 106.70)
        let end = GeoMath.offset(start, north: 200, east: 0)
        let before = GeoMath.project(GeoMath.offset(start, north: -50, east: 0), start, end)
        let after = GeoMath.project(GeoMath.offset(start, north: 260, east: 0), start, end)
        #expect(before.t == 0)
        #expect(abs(before.distance - 50) < 0.5)
        #expect(after.t == 1)
        #expect(abs(after.distance - 60) < 0.5)
    }

    @Test func angleDifference() {
        #expect(GeoMath.angleDifference(350, 10) == 20)
        #expect(GeoMath.angleDifference(90, 270) == 180)
    }
}
