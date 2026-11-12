import Foundation

public struct RoutesClient: Sendable {
    public static let path = "route/v1"
    public static let shapePrecision = 1e6

    private let transport: StadiaTransport

    public init(config: StadiaConfig, http: any HTTPClient = URLSession.shared) {
        transport = StadiaTransport(config: config, http: http)
    }

    public func computeRoute(from origin: Coordinate, heading: Double?, to destination: Place, via stops: [Place] = []) async throws -> RouteDTO {
        try await computeRoutes(from: origin, heading: heading, to: destination, via: stops, alternates: 0)[0]
    }

    /// Tuyến chính rồi tới các tuyến thay thế (Valhalla chỉ trả tuyến thay thế khi không có điểm dừng).
    public func computeRoutes(from origin: Coordinate, heading: Double?, to destination: Place, via stops: [Place] = [], alternates: Int = 2) async throws -> [RouteDTO] {
        var locations: [ValhallaRouteRequest.Location] = [
            .init(lat: origin.latitude, lon: origin.longitude,
                  heading: heading.map { Int(GeoMath.normalize($0).rounded()) % 360 },
                  headingTolerance: heading == nil ? nil : 60),
        ]
        for p in stops + [destination] {
            locations.append(.init(lat: p.coordinate.latitude, lon: p.coordinate.longitude, heading: nil, headingTolerance: nil))
        }
        let body = ValhallaRouteRequest(locations: locations, alternates: stops.isEmpty && alternates > 0 ? alternates : nil)
        let request = transport.request(transport.url(Self.path), method: "POST", body: try JSONEncoder().encode(body))
        let response = try await transport.send(request, as: ValhallaRouteResponse.self)
        var routes = [try Self.makeRoute(response.trip, destination: destination, stops: stops)]
        for alt in response.alternates ?? [] {
            if let dto = try? Self.makeRoute(alt.trip, destination: destination, stops: []) { routes.append(dto) }
        }
        return routes
    }

    static func makeRoute(_ response: ValhallaRouteResponse, destination: Place) throws -> RouteDTO {
        try makeRoute(response.trip, destination: destination, stops: [])
    }

    static func makeRoute(_ trip: ValhallaRouteResponse.Trip?, destination: Place, stops: [Place]) throws -> RouteDTO {
        guard let trip, let legs = trip.legs, !legs.isEmpty else { throw APIError.noRoute }
        var steps: [StepDTO] = []
        for (legIndex, leg) in legs.enumerated() {
            let shape = PolylineCodec.decode(leg.shape ?? "", precision: shapePrecision)
            let maneuvers = leg.maneuvers ?? []
            for (i, m) in maneuvers.enumerated() {
                guard let maneuver = Maneuver(valhallaType: m.type ?? 0) else {
                    // Tới điểm dừng giữa đường (không phải đích cuối): giữ lại thành một bước để báo và rung.
                    if [4, 5, 6].contains(m.type ?? 0), legIndex < legs.count - 1, stops.indices.contains(legIndex) {
                        let at = shape.isEmpty ? [] : [shape[min(max(m.beginShapeIndex ?? 0, 0), shape.count - 1)]]
                        steps.append(StepDTO(
                            maneuver: .waypoint,
                            instruction: "Đến điểm dừng: \(stops[legIndex].name)",
                            distanceMeters: 0,
                            durationSeconds: 0,
                            encodedPolyline: PolylineCodec.encode(at),
                            spokenEnglish: "You have reached your stop, \(stops[legIndex].name)."
                        ))
                    }
                    continue
                }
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
                    encodedPolyline: PolylineCodec.encode(points),
                    spokenEnglish: m.verbalAlert ?? m.instruction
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
            steps: steps,
            stops: stops
        )
    }
}
