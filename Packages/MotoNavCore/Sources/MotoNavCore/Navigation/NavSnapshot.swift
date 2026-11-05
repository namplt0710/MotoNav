import Foundation

public struct NavSnapshot: Sendable, Hashable {
    public var progressMeters: Double
    public var remainingMeters: Double
    public var remainingSeconds: Double
    public var eta: Date

    public var snappedCoordinate: Coordinate
    public var distanceFromRoute: Double
    public var routeBearing: Double

    public var currentStepIndex: Int
    public var nextStepIndex: Int?
    public var distanceToNextStep: Double

    public var nextActionableStepIndex: Int?
    public var nextActionableKind: HapticKind
    public var distanceToNextActionable: Double

    public var isOffRoute: Bool
    public var hasArrived: Bool
    public var displayHeading: Double

    public init(
        progressMeters: Double = 0, remainingMeters: Double = 0, remainingSeconds: Double = 0, eta: Date = Date(),
        snappedCoordinate: Coordinate = Coordinate(0, 0), distanceFromRoute: Double = 0, routeBearing: Double = 0,
        currentStepIndex: Int = 0, nextStepIndex: Int? = nil, distanceToNextStep: Double = 0,
        nextActionableStepIndex: Int? = nil, nextActionableKind: HapticKind = .none, distanceToNextActionable: Double = 0,
        isOffRoute: Bool = false, hasArrived: Bool = false, displayHeading: Double = 0
    ) {
        self.progressMeters = progressMeters
        self.remainingMeters = remainingMeters
        self.remainingSeconds = remainingSeconds
        self.eta = eta
        self.snappedCoordinate = snappedCoordinate
        self.distanceFromRoute = distanceFromRoute
        self.routeBearing = routeBearing
        self.currentStepIndex = currentStepIndex
        self.nextStepIndex = nextStepIndex
        self.distanceToNextStep = distanceToNextStep
        self.nextActionableStepIndex = nextActionableStepIndex
        self.nextActionableKind = nextActionableKind
        self.distanceToNextActionable = distanceToNextActionable
        self.isOffRoute = isOffRoute
        self.hasArrived = hasArrived
        self.displayHeading = displayHeading
    }
}
