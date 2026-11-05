import Foundation

public struct PlacesClient: Sendable {
    public static let autocompletePath = "geocoding/v2/autocomplete"
    public static let detailsPath = "geocoding/v2/place_details"
    public static let country = "VN"
    public static let language = "vi"

    private let transport: StadiaTransport

    public init(config: StadiaConfig, http: any HTTPClient = URLSession.shared) {
        transport = StadiaTransport(config: config, http: http)
    }

    public func autocomplete(_ input: String, near: Coordinate?) async throws -> [PlaceSuggestion] {
        var query = [
            URLQueryItem(name: "text", value: input),
            URLQueryItem(name: "boundary.country", value: Self.country),
            URLQueryItem(name: "lang", value: Self.language),
            URLQueryItem(name: "size", value: "10"),
        ]
        if let near {
            query.append(URLQueryItem(name: "focus.point.lat", value: String(near.latitude)))
            query.append(URLQueryItem(name: "focus.point.lon", value: String(near.longitude)))
        }
        let request = transport.request(transport.url(Self.autocompletePath, query: query), method: "GET")
        let response = try await transport.send(request, as: GeocodingResponse.self)
        return (response.features ?? []).compactMap { f in
            guard let p = f.properties, let gid = p.gid else { return nil }
            return PlaceSuggestion(
                placeId: gid,
                mainText: p.name ?? "",
                secondaryText: p.coarseLocation ?? p.formattedAddressLine ?? "",
                distanceMeters: p.distance.map { Int(($0 * 1000).rounded()) },
                coordinate: f.coordinate
            )
        }
    }

    /// Dùng toạ độ có sẵn trong gợi ý; chỉ gọi place_details (tốn 20 credit) khi gợi ý thiếu toạ độ.
    public func place(for suggestion: PlaceSuggestion) async throws -> Place {
        if let coordinate = suggestion.coordinate {
            return Place(id: suggestion.placeId, name: suggestion.mainText, address: suggestion.secondaryText, coordinate: coordinate)
        }
        return try await details(placeId: suggestion.placeId)
    }

    public func details(placeId: String) async throws -> Place {
        let url = transport.url(Self.detailsPath, query: [
            URLQueryItem(name: "ids", value: placeId),
            URLQueryItem(name: "lang", value: Self.language),
        ])
        let response = try await transport.send(transport.request(url, method: "GET"), as: GeocodingResponse.self)
        guard let feature = response.features?.first, let coordinate = feature.coordinate else {
            throw APIError.decoding("Thiếu toạ độ địa điểm")
        }
        let p = feature.properties
        return Place(
            id: p?.gid ?? placeId,
            name: p?.name ?? "",
            address: p?.formattedAddressLine ?? p?.coarseLocation ?? "",
            coordinate: coordinate
        )
    }
}
