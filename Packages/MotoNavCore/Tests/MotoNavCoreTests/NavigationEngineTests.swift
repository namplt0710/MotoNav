import Foundation
import Testing
@testable import MotoNavCore

func fix(_ c: Coordinate, t: TimeInterval, accuracy: Double = 5, course: Double = -1, speed: Double = -1) -> LocationFix {
    LocationFix(coordinate: c, horizontalAccuracy: accuracy, course: course, speed: speed, timestamp: Date(timeIntervalSince1970: 10_000 + t))
}

func onRoute(_ route: NavRoute, _ d: Double, t: TimeInterval, moving: Bool = true) -> LocationFix {
    fix(route.coordinate(atDistance: d), t: t, course: moving ? route.bearing(atDistance: d) : -1, speed: moving ? 8 : -1)
}

struct NavigationEngineTests {
    let route = TestRoutes.lShape()

    @Test func distanceToTurnDecreases() {
        var engine = NavigationEngine(route: route)
        var previous = Double.infinity
        var d = 0.0
        while d < 495 {
            let s = engine.update(onRoute(route, d, t: d / 10))
            #expect(s.nextActionableStepIndex == 1)
            #expect(s.distanceToNextActionable < previous)
            #expect(abs(s.progressMeters - d) < 2)
            #expect(s.currentStepIndex == 0)
            #expect(!s.isOffRoute)
            previous = s.distanceToNextActionable
            if d == 450 { #expect(abs(s.distanceToNextActionable - 50) <= 3) }
            d += 10
        }
    }

    @Test func afterTurnHeadsToDestination() {
        var engine = NavigationEngine(route: route)
        var s = engine.update(onRoute(route, 0, t: 0))
        for (i, d) in stride(from: 10.0, through: 600, by: 10).enumerated() {
            s = engine.update(onRoute(route, d, t: Double(i + 1)))
        }
        #expect(s.currentStepIndex == 1)
        #expect(s.nextStepIndex == nil)
        #expect(s.nextActionableStepIndex == nil)
        #expect(abs(s.distanceToNextActionable - (route.totalDistance - 600)) < 2)
        #expect(abs(s.routeBearing - 270) < 2)
        #expect(!s.hasArrived)
    }

    @Test func remainingTimeAndEta() {
        var engine = NavigationEngine(route: route)
        let s = engine.update(onRoute(route, 250, t: 0))
        let total = Double(route.steps.reduce(0) { $0 + $1.durationSeconds })
        let expected = Double(route.steps[0].durationSeconds) * 0.5 + Double(route.steps[1].durationSeconds)
        #expect(abs(s.remainingSeconds - expected) < 2)
        #expect(s.remainingSeconds < total)
        #expect(abs(s.eta.timeIntervalSince(Date(timeIntervalSince1970: 10_000)) - s.remainingSeconds) < 0.01)
        #expect(abs(s.remainingMeters - (route.totalDistance - 250)) < 2)
    }

    @Test func offRouteNeedsThreeFixesAndFiveSeconds() {
        var engine = NavigationEngine(route: route)
        _ = engine.update(onRoute(route, 200, t: -2))
        var results: [Bool] = []
        for i in 0..<4 {
            let p = GeoMath.offset(route.coordinate(atDistance: 220), north: 0, east: 60)
            let s = engine.update(fix(p, t: Double(i) * 2))
            #expect(s.distanceFromRoute > 55)
            results.append(s.isOffRoute)
        }
        #expect(results == [false, false, false, true])
    }

    @Test func returningToRouteResetsCounter() {
        var engine = NavigationEngine(route: route)
        let off = GeoMath.offset(route.coordinate(atDistance: 220), north: 0, east: 60)
        _ = engine.update(fix(off, t: 0))
        _ = engine.update(fix(off, t: 2))
        _ = engine.update(onRoute(route, 230, t: 4))
        _ = engine.update(fix(off, t: 6))
        let s = engine.update(fix(off, t: 12))
        #expect(!s.isOffRoute)
    }

    @Test func inaccurateFixesAreIgnored() {
        var engine = NavigationEngine(route: route)
        let off = GeoMath.offset(route.coordinate(atDistance: 220), north: 0, east: 60)
        for i in 0..<6 {
            let s = engine.update(fix(off, t: Double(i) * 2, accuracy: 80))
            #expect(!s.isOffRoute)
        }
    }

    @Test func progressDoesNotJumpBack() {
        var engine = NavigationEngine(route: route)
        let a = engine.update(onRoute(route, 300, t: 0, moving: false))
        let b = engine.update(onRoute(route, 290, t: 1, moving: false))
        #expect(b.progressMeters >= a.progressMeters - 15)
        #expect(abs(b.progressMeters - 290) < 2)
        let c = engine.update(onRoute(route, 240, t: 2, moving: false))
        #expect(c.progressMeters >= b.progressMeters - 15 - 0.001)
    }

    @Test func arrivesAtEnd() {
        var engine = NavigationEngine(route: route)
        _ = engine.update(onRoute(route, 700, t: 0))
        let s = engine.update(fix(route.coordinates.last!, t: 5))
        #expect(s.hasArrived)
        #expect(!s.isOffRoute)
        let after = engine.update(onRoute(route, 600, t: 10))
        #expect(after.hasArrived)
    }

    @Test func snapsToCorrectBranchOfUTurn() {
        let u = TestRoutes.uShape()
        let between = GeoMath.offset(TestRoutes.origin, north: 150, east: 7)

        var southbound = NavigationEngine(route: u)
        let s1 = southbound.update(fix(between, t: 0, course: 180, speed: 8))
        #expect(s1.progressMeters > 300)
        #expect(abs(s1.routeBearing - 180) < 2)

        var northbound = NavigationEngine(route: u)
        let s2 = northbound.update(fix(between, t: 0, course: 0, speed: 8))
        #expect(s2.progressMeters < 300)
        #expect(abs(s2.routeBearing) < 2 || abs(s2.routeBearing - 360) < 2)
    }

    @Test func displayHeadingFallsBackToRoute() {
        var engine = NavigationEngine(route: route)
        let moving = engine.update(fix(route.coordinate(atDistance: 100), t: 0, course: 10, speed: 5))
        #expect(moving.displayHeading == 10)
        let still = engine.update(fix(route.coordinate(atDistance: 105), t: 1, course: 10, speed: 0.5))
        #expect(still.displayHeading == 10)
        let fresh = NavigationEngine(route: route)
        var e2 = fresh
        let noCourse = e2.update(fix(route.coordinate(atDistance: 105), t: 1, course: -1, speed: 0))
        #expect(abs(noCourse.displayHeading - noCourse.routeBearing) < 0.001)
    }

    @Test func farFixTriggersFullRescan() {
        var engine = NavigationEngine(route: route)
        _ = engine.update(onRoute(route, 0, t: 0))
        let s = engine.update(onRoute(route, 750, t: 1))
        #expect(abs(s.progressMeters - 750) < 2)
    }
}

struct OppositeCarriagewayTests {
    let u = TestRoutes.uShape()

    @Test func stoppedNearOtherCarriagewayStaysOnOwnSide() {
        var engine = NavigationEngine(route: u)
        var t = 0.0
        for d in stride(from: 0.0, through: 140, by: 10) {
            _ = engine.update(onRoute(u, d, t: t))
            t += 1
        }
        let nearEastLane = GeoMath.offset(TestRoutes.origin, north: 150, east: 9)
        let s = engine.update(fix(nearEastLane, t: t, course: -1, speed: 0))
        #expect(s.progressMeters < 300)
        #expect(abs(s.displayHeading) < 2 || abs(s.displayHeading - 360) < 2)
    }

    @Test func jitterTowardOtherLaneWhileSouthbound() {
        var engine = NavigationEngine(route: u)
        var t = 0.0
        for d in stride(from: 0.0, through: 450, by: 10) {
            _ = engine.update(onRoute(u, d, t: t))
            t += 1
        }
        for k in 0..<5 {
            let nearWestLane = GeoMath.offset(TestRoutes.origin, north: 160 - Double(k) * 3, east: 5)
            let s = engine.update(fix(nearWestLane, t: t, course: -1, speed: 0.5))
            #expect(s.progressMeters > 300, "k=\(k) progress=\(s.progressMeters)")
            #expect(abs(s.routeBearing - 180) < 2)
            t += 1
        }
    }

    @Test func forgetsOldCourse() {
        var engine = NavigationEngine(route: u)
        _ = engine.update(fix(TestRoutes.origin, t: 0, course: 0, speed: 8))
        let s = engine.update(fix(GeoMath.offset(TestRoutes.origin, north: 5, east: 0), t: 60, course: -1, speed: 0))
        #expect(abs(s.displayHeading - s.routeBearing) < 0.01)
    }
}
