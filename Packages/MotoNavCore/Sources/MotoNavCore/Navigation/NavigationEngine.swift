import Foundation

public struct NavigationEngine: Sendable {
    public static let windowBehind = 5
    public static let windowAhead = 80
    public static let wrongDirectionPenalty = 20.0
    public static let rescanDistance = 60.0
    public static let maxBacktrack = 15.0
    public static let stepLookahead = 3.0
    public static let offRouteMinDistance = 40.0
    public static let offRouteIgnoreAccuracy = 50.0
    public static let offRouteMinCount = 3
    public static let offRouteMinDuration: TimeInterval = 5
    public static let arrivalDistance = 30.0

    public let route: NavRoute
    private var lastSegment = 0
    private var lastProgress: Double?
    private var offRouteCount = 0
    private var firstOffRouteTime: Date?
    private var arrived = false

    public init(route: NavRoute) {
        self.route = route
    }

    public mutating func update(_ fix: LocationFix) -> NavSnapshot {
        let snap = snap(fix)
        lastSegment = snap.segment

        var progress = snap.progress
        if let lastProgress { progress = max(progress, lastProgress - Self.maxBacktrack) }
        progress = min(max(progress, 0), route.totalDistance)
        lastProgress = progress

        let next = nextStep(after: progress, actionableOnly: false)
        let actionable = nextStep(after: progress, actionableOnly: true)
        let currentStep = max((next.index ?? route.steps.count) - 1, 0)
        let remaining = max(route.totalDistance - progress, 0)
        let remainingSeconds = remainingDuration(progress: progress, step: currentStep)

        updateOffRoute(fix: fix, distance: snap.distance)
        let isOffRoute = offRouteCount >= Self.offRouteMinCount
            && firstOffRouteTime.map { fix.timestamp.timeIntervalSince($0) >= Self.offRouteMinDuration } == true

        if remaining < Self.arrivalDistance || GeoMath.distance(fix.coordinate, route.destination.coordinate) < Self.arrivalDistance {
            arrived = true
        }

        return NavSnapshot(
            progressMeters: progress,
            remainingMeters: remaining,
            remainingSeconds: remainingSeconds,
            eta: fix.timestamp.addingTimeInterval(remainingSeconds),
            snappedCoordinate: snap.projected,
            distanceFromRoute: snap.distance,
            routeBearing: snap.bearing,
            currentStepIndex: currentStep,
            nextStepIndex: next.index,
            distanceToNextStep: next.distance,
            nextActionableStepIndex: actionable.index,
            nextActionableKind: actionable.index.map { route.steps[$0].maneuver.hapticKind } ?? .none,
            distanceToNextActionable: actionable.distance,
            isOffRoute: isOffRoute && !arrived,
            hasArrived: arrived,
            displayHeading: fix.hasValidCourse ? fix.course : snap.bearing
        )
    }

    private struct Snap {
        var segment: Int
        var progress: Double
        var distance: Double
        var projected: Coordinate
        var bearing: Double
    }

    private func snap(_ fix: LocationFix) -> Snap {
        let coords = route.coordinates
        guard route.segmentCount > 0 else {
            return Snap(segment: 0, progress: 0, distance: GeoMath.distance(fix.coordinate, coords[0]), projected: coords[0], bearing: 0)
        }
        let last = route.segmentCount - 1
        let lo = min(max(lastSegment - Self.windowBehind, 0), last)
        let hi = min(lastSegment + Self.windowAhead, last)
        var best = bestSegment(in: lo...hi, fix: fix)
        if best.distance > Self.rescanDistance && (lo > 0 || hi < last) {
            best = bestSegment(in: 0...last, fix: fix)
        }
        return best
    }

    private func bestSegment(in range: ClosedRange<Int>, fix: LocationFix) -> Snap {
        let coords = route.coordinates
        var best: Snap?
        var bestScore = Double.infinity
        for i in range {
            let a = coords[i], b = coords[i + 1]
            let p = GeoMath.project(fix.coordinate, a, b)
            let bearing = GeoMath.bearing(a, b)
            var score = p.distance
            if fix.hasValidCourse && GeoMath.angleDifference(bearing, fix.course) > 90 {
                score += Self.wrongDirectionPenalty
            }
            if score < bestScore {
                bestScore = score
                best = Snap(segment: i, progress: route.cumulative[i] + p.t * route.segmentLength(i), distance: p.distance, projected: p.projected, bearing: bearing)
            }
        }
        return best!
    }

    private func nextStep(after progress: Double, actionableOnly: Bool) -> (index: Int?, distance: Double) {
        for j in route.steps.indices.dropFirst() where route.stepStartDistance[j] > progress + Self.stepLookahead {
            if actionableOnly && route.steps[j].maneuver.hapticKind == .none { continue }
            return (j, route.stepStartDistance[j] - progress)
        }
        return (nil, max(route.totalDistance - progress, 0))
    }

    private func remainingDuration(progress: Double, step: Int) -> Double {
        guard route.steps.indices.contains(step) else { return 0 }
        let length = route.stepLength(step)
        let end = route.stepStartDistance[step] + length
        let fraction = length > 0 ? min(max((end - progress) / length, 0), 1) : 0
        var seconds = Double(route.steps[step].durationSeconds) * fraction
        for j in route.steps.indices where j > step {
            seconds += Double(route.steps[j].durationSeconds)
        }
        return seconds
    }

    private mutating func updateOffRoute(fix: LocationFix, distance: Double) {
        guard fix.horizontalAccuracy <= Self.offRouteIgnoreAccuracy else { return }
        if distance > max(Self.offRouteMinDistance, fix.horizontalAccuracy) {
            if offRouteCount == 0 { firstOffRouteTime = fix.timestamp }
            offRouteCount += 1
        } else {
            offRouteCount = 0
            firstOffRouteTime = nil
        }
    }
}
