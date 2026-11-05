public struct PlaceSuggestion: Hashable, Sendable, Identifiable {
    public var placeId: String
    public var mainText: String
    public var secondaryText: String
    public var distanceMeters: Int?

    public var id: String { placeId }

    public init(placeId: String, mainText: String, secondaryText: String, distanceMeters: Int?) {
        self.placeId = placeId
        self.mainText = mainText
        self.secondaryText = secondaryText
        self.distanceMeters = distanceMeters
    }
}

struct AutocompleteRequest: Encodable {
    struct Circle: Encodable {
        let center: LatLng
        let radius: Double
    }

    struct LocationBias: Encodable { let circle: Circle }

    let input: String
    let sessionToken: String
    let languageCode = "vi"
    let regionCode = "vn"
    let includedRegionCodes = ["vn"]
    let locationBias: LocationBias?
    let origin: LatLng?
}

struct AutocompleteResponse: Decodable {
    struct Text: Decodable { let text: String? }
    struct Structured: Decodable {
        let mainText: Text?
        let secondaryText: Text?
    }

    struct Prediction: Decodable {
        let placeId: String?
        let text: Text?
        let structuredFormat: Structured?
        let distanceMeters: Int?
    }

    struct Suggestion: Decodable { let placePrediction: Prediction? }

    let suggestions: [Suggestion]?
}

struct PlaceDetailsResponse: Decodable {
    struct DisplayName: Decodable { let text: String? }

    let id: String?
    let displayName: DisplayName?
    let formattedAddress: String?
    let location: LatLng?
}
