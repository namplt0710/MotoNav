import Foundation

public struct RerouteThrottle: Sendable {
    public var minInterval: TimeInterval
    private var lastAttempt: Date?

    public init(minInterval: TimeInterval = 15) {
        self.minInterval = minInterval
    }

    public func canReroute(now: Date) -> Bool {
        guard let lastAttempt else { return true }
        return now.timeIntervalSince(lastAttempt) >= minInterval
    }

    public mutating func shouldReroute(now: Date) -> Bool {
        guard canReroute(now: now) else { return false }
        lastAttempt = now
        return true
    }

    public mutating func reset() {
        lastAttempt = nil
    }
}
