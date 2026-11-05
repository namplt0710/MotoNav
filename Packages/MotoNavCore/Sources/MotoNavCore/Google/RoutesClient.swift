import Foundation

public struct RoutesClient: Sendable {
    public static let endpoint = URL(string: "https://routes.googleapis.com/directions/v2:computeRoutes")!
    public static let fieldMask = "routes.distanceMeters,routes.duration,routes.warnings,routes.legs.steps.distanceMeters,routes.legs.steps.staticDuration,routes.legs.steps.polyline.encodedPolyline,routes.legs.steps.navigationInstruction"

    private let transport: GoogleTransport

    public init(config: GoogleConfig, http: any HTTPClient = URLSession.shared) {
        transport = GoogleTransport(config: config, http: http)
    }

    public func computeRoute(from origin: Coordinate, heading: Double?, to destination: Place) async throws -> RouteDTO {
        let headingValue = heading.map { Int(GeoMath.normalize($0).rounded()) % 360 }
        let destinationWaypoint = destination.id.isEmpty
            ? ComputeRoutesRequest.Waypoint(location: .init(latLng: LatLng(destination.coordinate), heading: nil))
            : ComputeRoutesRequest.Waypoint(placeId: destination.id)
        let body = ComputeRoutesRequest(
            origin: .init(location: .init(latLng: LatLng(origin), heading: headingValue)),
            destination: destinationWaypoint
        )
        let request = transport.request(Self.endpoint, method: "POST", fieldMask: Self.fieldMask, body: try JSONEncoder().encode(body))
        let response = try await transport.send(request, as: ComputeRoutesResponse.self)
        return try Self.makeRoute(response, destination: destination)
    }

    static func makeRoute(_ response: ComputeRoutesResponse, destination: Place) throws -> RouteDTO {
        guard let route = response.routes?.first else { throw GoogleAPIError.noRoute }
        let steps = (route.legs ?? []).flatMap { $0.steps ?? [] }.map { s in
            StepDTO(
                maneuver: Maneuver(googleValue: s.navigationInstruction?.maneuver),
                instruction: s.navigationInstruction?.instructions ?? "",
                distanceMeters: s.distanceMeters ?? 0,
                durationSeconds: GoogleDuration.seconds(s.staticDuration),
                encodedPolyline: s.polyline?.encodedPolyline ?? ""
            )
        }
        guard !steps.isEmpty else { throw GoogleAPIError.noRoute }
        return RouteDTO(
            destination: destination,
            distanceMeters: route.distanceMeters ?? 0,
            durationSeconds: GoogleDuration.seconds(route.duration),
            warnings: route.warnings ?? [],
            steps: steps
        )
    }
}
