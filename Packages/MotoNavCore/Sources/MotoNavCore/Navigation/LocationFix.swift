import Foundation

public struct LocationFix: Sendable, Hashable {
    public var coordinate: Coordinate
    public var horizontalAccuracy: Double
    public var course: Double
    public var speed: Double
    public var timestamp: Date

    public init(coordinate: Coordinate, horizontalAccuracy: Double = 5, course: Double = -1, speed: Double = -1, timestamp: Date = Date()) {
        self.coordinate = coordinate
        self.horizontalAccuracy = horizontalAccuracy
        self.course = course
        self.speed = speed
        self.timestamp = timestamp
    }

    public var hasValidCourse: Bool { course >= 0 && speed > 2 }
}
