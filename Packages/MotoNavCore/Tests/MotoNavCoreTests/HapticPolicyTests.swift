import Foundation
import Testing
@testable import MotoNavCore

struct HapticPolicyTests {
    let settings = NavSettings()

    private func walk(_ route: NavRoute, from start: Double = 0, step: Double = 10) -> [(Double, [HapticCue])] {
        var engine = NavigationEngine(route: route)
        var policy = HapticPolicy()
        var out: [(Double, [HapticCue])] = []
        var d = start, t = 0.0
        while d <= route.totalDistance + step {
            let s = engine.update(onRoute(route, d, t: t))
            out.append((d, policy.cues(for: s, settings: settings)))
            d += step
            t += 1
        }
        return out
    }

    @Test func lShapeSequence() {
        let cues = walk(TestRoutes.lShape()).map(\.1).filter { !$0.isEmpty }
        #expect(cues == [[.early(.left)], [.now(.left)], [.early(.arrival)], [.arrived]])
    }

    @Test func lShapeTiming() {
        let fired = walk(TestRoutes.lShape()).filter { !$0.1.isEmpty }
        #expect((395.0...410).contains(fired[0].0))
        #expect((470.0...480).contains(fired[1].0))
    }

    @Test func jitterFiresEarlyOnce() {
        var policy = HapticPolicy()
        var all: [HapticCue] = []
        for d in [99.0, 101, 99, 101, 98] {
            let s = NavSnapshot(remainingMeters: 1000, nextActionableStepIndex: 1, nextActionableKind: .right, distanceToNextActionable: d)
            all += policy.cues(for: s, settings: settings)
        }
        #expect(all == [.early(.right)])
    }

    @Test func shortStepFiresEarlyImmediately() {
        let o = TestRoutes.origin
        let corner = GeoMath.offset(o, north: 60, east: 0)
        let route = NavRoute(dto: TestRoutes.route([
            TestRoutes.step(.depart, TestRoutes.line(from: o, north: 60)),
            TestRoutes.step(.turnRight, TestRoutes.line(from: corner, east: 400)),
        ]))
        let first = walk(route)[0]
        #expect(first.1 == [.early(.right)])
    }

    @Test func skipsNoneSteps() {
        let o = TestRoutes.origin
        let a = GeoMath.offset(o, north: 200, east: 0)
        let b = GeoMath.offset(o, north: 400, east: 0)
        let route = NavRoute(dto: TestRoutes.route([
            TestRoutes.step(.depart, TestRoutes.line(from: o, north: 200)),
            TestRoutes.step(.nameChange, TestRoutes.line(from: a, north: 200)),
            TestRoutes.step(.turnLeft, TestRoutes.line(from: b, east: -300)),
        ]))
        let fired = walk(route).filter { !$0.1.isEmpty }
        #expect(fired.first?.1 == [.early(.left)])
        #expect((295.0...310).contains(fired.first?.0 ?? 0))
        #expect(fired.map(\.1).flatMap { $0 }.filter { $0 == .early(.left) }.count == 1)
    }

    @Test func resetAllowsRefire() {
        var policy = HapticPolicy()
        let s = NavSnapshot(remainingMeters: 1000, nextActionableStepIndex: 1, nextActionableKind: .left, distanceToNextActionable: 80)
        let first = policy.cues(for: s, settings: settings)
        let second = policy.cues(for: s, settings: settings)
        policy.reset()
        let afterReset = policy.cues(for: s, settings: settings)
        #expect(first == [.early(.left)])
        #expect(second.isEmpty)
        #expect(afterReset == [.early(.left)])
    }

    @Test func offRouteIsSilent() {
        var policy = HapticPolicy()
        let s = NavSnapshot(remainingMeters: 50, nextActionableStepIndex: 1, nextActionableKind: .left, distanceToNextActionable: 20, isOffRoute: true)
        let cues = policy.cues(for: s, settings: settings)
        #expect(cues.isEmpty)
    }

    @Test func respectsCustomEarlyDistance() {
        var policy = HapticPolicy()
        let custom = NavSettings(earlyHapticDistance: 200)
        let s = NavSnapshot(remainingMeters: 1000, nextActionableStepIndex: 2, nextActionableKind: .generic, distanceToNextActionable: 180)
        let cues = policy.cues(for: s, settings: custom)
        #expect(cues == [.early(.generic)])
    }

    @Test func throttle() {
        var throttle = RerouteThrottle()
        let t0 = Date(timeIntervalSince1970: 0)
        var results: [Bool] = []
        results.append(throttle.shouldReroute(now: t0))
        results.append(throttle.shouldReroute(now: t0.addingTimeInterval(10)))
        results.append(throttle.shouldReroute(now: t0.addingTimeInterval(15)))
        throttle.reset()
        results.append(throttle.shouldReroute(now: t0.addingTimeInterval(16)))
        #expect(results == [true, false, true, true])
    }
}
