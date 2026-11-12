import Foundation

public struct StepDTO: Codable, Hashable, Sendable {
    public var maneuver: Maneuver
    public var instruction: String
    public var distanceMeters: Int
    public var durationSeconds: Int
    public var encodedPolyline: String
    /// Câu đọc tiếng Anh do Valhalla tạo (verbal_transition_alert_instruction); nil với tuyến cũ.
    public var spokenEnglish: String?

    public init(maneuver: Maneuver, instruction: String, distanceMeters: Int, durationSeconds: Int, encodedPolyline: String, spokenEnglish: String? = nil) {
        self.maneuver = maneuver
        self.instruction = instruction
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.encodedPolyline = encodedPolyline
        self.spokenEnglish = spokenEnglish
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
    /// Các điểm dừng giữa đường, theo thứ tự; mỗi điểm có một bước `.waypoint` trong `steps`.
    public var stops: [Place]

    public init(id: UUID = UUID(), createdAt: Date = Date(), destination: Place, distanceMeters: Int, durationSeconds: Int, warnings: [String] = [], steps: [StepDTO], stops: [Place] = []) {
        self.id = id
        self.createdAt = createdAt
        self.destination = destination
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.warnings = warnings
        self.steps = steps
        self.stops = stops
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        destination = try c.decode(Place.self, forKey: .destination)
        distanceMeters = try c.decode(Int.self, forKey: .distanceMeters)
        durationSeconds = try c.decode(Int.self, forKey: .durationSeconds)
        warnings = try c.decodeIfPresent([String].self, forKey: .warnings) ?? []
        steps = try c.decode([StepDTO].self, forKey: .steps)
        stops = try c.decodeIfPresent([Place].self, forKey: .stops) ?? []
    }

    public func isNewer(than other: RouteDTO?) -> Bool {
        guard let other else { return true }
        return createdAt > other.createdAt
    }
}
