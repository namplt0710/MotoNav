import Foundation

struct LatLng: Codable, Sendable {
    let latitude: Double
    let longitude: Double

    init(_ c: Coordinate) {
        latitude = c.latitude
        longitude = c.longitude
    }
}

struct ComputeRoutesRequest: Encodable {
    struct Location: Encodable {
        let latLng: LatLng
        let heading: Int?
    }

    struct Waypoint: Encodable {
        var location: Location?
        var placeId: String?
    }

    let origin: Waypoint
    let destination: Waypoint
    let travelMode = "TWO_WHEELER"
    let routingPreference = "TRAFFIC_AWARE"
    let computeAlternativeRoutes = false
    let languageCode = "vi"
    let regionCode = "VN"
    let units = "METRIC"
    let polylineQuality = "HIGH_QUALITY"
    let polylineEncoding = "ENCODED_POLYLINE"
}

struct ComputeRoutesResponse: Decodable {
    struct Route: Decodable {
        let distanceMeters: Int?
        let duration: String?
        let warnings: [String]?
        let legs: [Leg]?
    }

    struct Leg: Decodable {
        let steps: [Step]?
    }

    struct Step: Decodable {
        struct Polyline: Decodable { let encodedPolyline: String? }
        struct Instruction: Decodable {
            let maneuver: String?
            let instructions: String?
        }

        let distanceMeters: Int?
        let staticDuration: String?
        let polyline: Polyline?
        let navigationInstruction: Instruction?
    }

    let routes: [Route]?
}

enum GoogleDuration {
    static func seconds(_ value: String?) -> Int {
        guard var s = value?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return 0 }
        if s.hasSuffix("s") { s.removeLast() }
        return Int((Double(s) ?? 0).rounded())
    }
}
