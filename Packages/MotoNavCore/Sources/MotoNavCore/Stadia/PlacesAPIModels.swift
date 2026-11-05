public struct PlaceSuggestion: Hashable, Sendable, Identifiable {
    public var placeId: String
    public var mainText: String
    public var secondaryText: String
    public var distanceMeters: Int?
    public var coordinate: Coordinate?

    public var id: String { placeId }

    public init(placeId: String, mainText: String, secondaryText: String, distanceMeters: Int?, coordinate: Coordinate? = nil) {
        self.placeId = placeId
        self.mainText = mainText
        self.secondaryText = secondaryText
        self.distanceMeters = distanceMeters
        self.coordinate = coordinate
    }
}

struct GeocodingResponse: Decodable {
    struct Feature: Decodable {
        struct Geometry: Decodable { let coordinates: [Double]? }
        struct Properties: Decodable {
            let gid: String?
            let name: String?
            let coarseLocation: String?
            let formattedAddressLine: String?
            let distance: Double?

            enum CodingKeys: String, CodingKey {
                case gid, name, distance
                case coarseLocation = "coarse_location"
                case formattedAddressLine = "formatted_address_line"
            }
        }

        let geometry: Geometry?
        let properties: Properties?

        var coordinate: Coordinate? {
            guard let c = geometry?.coordinates, c.count >= 2 else { return nil }
            return Coordinate(latitude: c[1], longitude: c[0])
        }
    }

    let features: [Feature]?
}
