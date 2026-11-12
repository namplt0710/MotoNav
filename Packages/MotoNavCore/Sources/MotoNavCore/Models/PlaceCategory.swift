import Foundation

public enum CategoryColor: String, Codable, CaseIterable, Sendable {
    case red, orange, yellow, green, teal, blue, purple, pink
}

public struct PlaceCategory: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var symbol: String
    public var color: CategoryColor
    public var places: [Place]

    public init(id: UUID = UUID(), name: String, symbol: String = "bookmark.fill", color: CategoryColor = .blue, places: [Place] = []) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.color = color
        self.places = places
    }

    public func contains(_ place: Place) -> Bool {
        places.contains { $0.isSameLocation(as: place) }
    }
}

extension Place {
    /// Cùng id, hoặc cùng tên và cách nhau dưới 25 m (cùng một nơi lấy từ hai nguồn khác nhau).
    public func isSameLocation(as other: Place) -> Bool {
        if id == other.id { return true }
        return name.caseInsensitiveCompare(other.name) == .orderedSame
            && GeoMath.distance(coordinate, other.coordinate) < 25
    }
}
