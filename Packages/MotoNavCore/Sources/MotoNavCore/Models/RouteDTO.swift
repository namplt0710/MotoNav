import Foundation

public struct StepDTO: Codable, Hashable, Sendable {
    public var maneuver: Maneuver
    public var instruction: String
    public var distanceMeters: Int
    public var durationSeconds: Int
    public var encodedPolyline: String

    public init(maneuver: Maneuver, instruction: String, distanceMeters: Int, durationSeconds: Int, encodedPolyline: String) {
        self.maneuver = maneuver
        self.instruction = instruction
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.encodedPolyline = encodedPolyline
    }
}

public struct RouteDTO: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var createdAt: Date
    public var destination: Place
    public var distanceMeters: Int
    public var durationSeconds: Int
    public var warnings: [String]
    public var steps: [StepDTO]

    public init(id: UUID = UUID(), createdAt: Date = Date(), destination: Place, distanceMeters: Int, durationSeconds: Int, warnings: [String] = [], steps: [StepDTO]) {
        self.id = id
        self.createdAt = createdAt
        self.destination = destination
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.warnings = warnings
        self.steps = steps
    }

    public func isNewer(than other: RouteDTO?) -> Bool {
        guard let other else { return true }
        return createdAt > other.createdAt
    }
}
