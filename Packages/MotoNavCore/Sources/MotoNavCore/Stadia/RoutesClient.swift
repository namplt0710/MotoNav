import Foundation

public struct RoutesClient: Sendable {
    public static let path = "route/v1"
    public static let shapePrecision = 1e6

    private let transport: StadiaTransport

    public init(config: StadiaConfig, http: any HTTPClient = URLSession.shared) {
        transport = StadiaTransport(config: config, http: http)
    }

    public func computeRoute(from origin: Coordinate, heading: Double?, to destination: Place) async throws -> RouteDTO {
        let body = ValhallaRouteRequest(locations: [
            .init(lat: origin.latitude, lon: origin.longitude,
                  heading: heading.map { Int(GeoMath.normalize($0).rounded()) % 360 },
                  headingTolerance: heading == nil ? nil : 60),
            .init(lat: destination.coordinate.latitude, lon: destination.coordinate.longitude, heading: nil, headingTolerance: nil),
        ])
        let request = transport.request(transport.url(Self.path), method: "POST", body: try JSONEncoder().encode(body))
        let response = try await transport.send(request, as: ValhallaRouteResponse.self)
        return try Self.makeRoute(response, destination: destination)
    }

    static func makeRoute(_ response: ValhallaRouteResponse, destination: Place) throws -> RouteDTO {
        guard let trip = response.trip, let legs = trip.legs, !legs.isEmpty else { throw APIError.noRoute }
        var steps: [StepDTO] = []
        for leg in legs {
            let shape = PolylineCodec.decode(leg.shape ?? "", precision: shapePrecision)
            let maneuvers = leg.maneuvers ?? []
            for (i, m) in maneuvers.enumerated() {
                guard let maneuver = Maneuver(valhallaType: m.type ?? 0) else { continue }
                let begin = min(max(m.beginShapeIndex ?? 0, 0), max(shape.count - 1, 0))
                let end = min(max(m.endShapeIndex ?? begin, begin), max(shape.count - 1, 0))
                let points = shape.isEmpty ? [] : Array(shape[begin...end])
                let instruction = VietnameseInstructions.text(.init(
                    type: m.type ?? 0,
                    streets: m.streetNames ?? [],
                    toward: (m.sign?.exitTowardElements ?? []).compactMap(\.text),
                    exitCount: m.roundaboutExitCount,
                    nextStreets: i + 1 < maneuvers.count ? (maneuvers[i + 1].streetNames ?? []) : [],
                    bearing: points.count >= 2 ? GeoMath.bearing(points[0], points[1]) : nil
                ))
                steps.append(StepDTO(
                    maneuver: maneuver,
                    instruction: instruction,
                    distanceMeters: Int(((m.length ?? 0) * 1000).rounded()),
                    durationSeconds: Int((m.time ?? 0).rounded()),
                    encodedPolyline: PolylineCodec.encode(points)
                ))
            }
        }
        guard !steps.isEmpty else { throw APIError.noRoute }

        var warnings: [String] = []
        if trip.summary?.hasHighway == true { warnings.append("Tuyến có đoạn cao tốc. Xe máy không được đi cao tốc, hãy kiểm tra lại.") }
        if trip.summary?.hasFerry == true { warnings.append("Tuyến có đi phà.") }
        if trip.summary?.hasToll == true { warnings.append("Tuyến có trạm thu phí.") }

        return RouteDTO(
            destination: destination,
            distanceMeters: Int(((trip.summary?.length ?? 0) * 1000).rounded()),
            durationSeconds: Int((trip.summary?.time ?? 0).rounded()),
            warnings: warnings,
            steps: steps
        )
    }
}
