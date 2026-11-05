import Foundation
@testable import MotoNavCore

enum TestRoutes {
    static let origin = Coordinate(10.7700, 106.7000)

    static func step(_ maneuver: Maneuver, _ points: [Coordinate], seconds: Int? = nil) -> StepDTO {
        var length = 0.0
        for i in 1..<max(points.count, 1) where i < points.count { length += GeoMath.distance(points[i - 1], points[i]) }
        return StepDTO(
            maneuver: maneuver,
            instruction: maneuver.rawValue,
            distanceMeters: Int(length.rounded()),
            durationSeconds: seconds ?? Int((length / 8).rounded()),
            encodedPolyline: PolylineCodec.encode(points)
        )
    }

    static func route(_ steps: [StepDTO], createdAt: Date = Date(timeIntervalSince1970: 1_000)) -> RouteDTO {
        let lastPoint = steps.last.flatMap { PolylineCodec.decode($0.encodedPolyline).last } ?? origin
        return RouteDTO(
            createdAt: createdAt,
            destination: Place(id: "dest", name: "Đích", address: "Địa chỉ", coordinate: lastPoint),
            distanceMeters: steps.reduce(0) { $0 + $1.distanceMeters },
            durationSeconds: steps.reduce(0) { $0 + $1.durationSeconds },
            steps: steps
        )
    }

    static func line(from start: Coordinate, north: Double = 0, east: Double = 0, every spacing: Double = 50) -> [Coordinate] {
        let length = hypot(north, east)
        let n = max(Int((length / spacing).rounded(.up)), 1)
        return (0...n).map { i in
            let f = Double(i) / Double(n)
            return GeoMath.offset(start, north: north * f, east: east * f)
        }
    }

    static var corner: Coordinate { GeoMath.offset(origin, north: 500, east: 0) }

    /// Bắc 500 m rồi TURN_LEFT đi Tây 300 m.
    static func lShape() -> NavRoute {
        NavRoute(dto: lShapeDTO())
    }

    static func lShapeDTO() -> RouteDTO {
        route([
            step(.depart, line(from: origin, north: 500)),
            step(.turnLeft, line(from: corner, east: -300)),
        ])
    }

    /// Bắc 300 m, quay đầu, đi Nam 300 m trên làn cách 15 m về phía Đông.
    static func uShape() -> NavRoute {
        let top = GeoMath.offset(origin, north: 300, east: 0)
        let topEast = GeoMath.offset(top, north: 0, east: 15)
        return NavRoute(dto: route([
            step(.depart, line(from: origin, north: 300)),
            step(.uturnRight, [top, topEast] + line(from: topEast, north: -300).dropFirst()),
        ]))
    }
}
