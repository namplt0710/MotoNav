import Foundation

public struct ParkingSpot: Codable, Hashable, Sendable {
    public var coordinate: Coordinate
    public var savedAt: Date
    public var placeName: String
    public var note: String
    public var photoFileName: String?

    public init(coordinate: Coordinate, savedAt: Date = Date(), placeName: String = "", note: String = "", photoFileName: String? = nil) {
        self.coordinate = coordinate
        self.savedAt = savedAt
        self.placeName = placeName
        self.note = note
        self.photoFileName = photoFileName
    }
}
