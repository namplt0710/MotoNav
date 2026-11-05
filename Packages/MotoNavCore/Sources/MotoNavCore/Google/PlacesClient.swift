import Foundation

public struct PlacesClient: Sendable {
    public static let autocompleteURL = URL(string: "https://places.googleapis.com/v1/places:autocomplete")!
    public static let detailsFieldMask = "id,displayName,formattedAddress,location"

    private let transport: GoogleTransport

    public init(config: GoogleConfig, http: any HTTPClient = URLSession.shared) {
        transport = GoogleTransport(config: config, http: http)
    }

    public static func newSessionToken() -> String { UUID().uuidString }

    public func autocomplete(_ input: String, near: Coordinate?, sessionToken: String) async throws -> [PlaceSuggestion] {
        let body = AutocompleteRequest(
            input: input,
            sessionToken: sessionToken,
            locationBias: near.map { .init(circle: .init(center: LatLng($0), radius: 30000.0)) },
            origin: near.map(LatLng.init)
        )
        let request = transport.request(Self.autocompleteURL, method: "POST", body: try JSONEncoder().encode(body))
        let response = try await transport.send(request, as: AutocompleteResponse.self)
        return (response.suggestions ?? []).compactMap { s in
            guard let p = s.placePrediction, let id = p.placeId else { return nil }
            return PlaceSuggestion(
                placeId: id,
                mainText: p.structuredFormat?.mainText?.text ?? p.text?.text ?? "",
                secondaryText: p.structuredFormat?.secondaryText?.text ?? "",
                distanceMeters: p.distanceMeters
            )
        }
    }

    public func details(placeId: String, sessionToken: String) async throws -> Place {
        var components = URLComponents(string: "https://places.googleapis.com/v1/places/")!
        components.path += placeId
        components.queryItems = [
            URLQueryItem(name: "languageCode", value: "vi"),
            URLQueryItem(name: "sessionToken", value: sessionToken),
        ]
        let request = transport.request(components.url!, method: "GET", fieldMask: Self.detailsFieldMask)
        let r = try await transport.send(request, as: PlaceDetailsResponse.self)
        guard let location = r.location else { throw GoogleAPIError.decoding("Thiếu location") }
        return Place(
            id: r.id ?? placeId,
            name: r.displayName?.text ?? "",
            address: r.formattedAddress ?? "",
            coordinate: Coordinate(latitude: location.latitude, longitude: location.longitude)
        )
    }
}
