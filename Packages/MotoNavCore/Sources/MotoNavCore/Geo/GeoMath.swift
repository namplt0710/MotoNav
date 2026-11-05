import Foundation

public enum GeoMath {
    public static let earthRadius = 6_371_000.0

    public static func distance(_ a: Coordinate, _ b: Coordinate) -> Double {
        let φ1 = a.latitude.radians, φ2 = b.latitude.radians
        let dφ = (b.latitude - a.latitude).radians
        let dλ = (b.longitude - a.longitude).radians
        let h = sin(dφ / 2) * sin(dφ / 2) + cos(φ1) * cos(φ2) * sin(dλ / 2) * sin(dλ / 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }

    public static func bearing(_ a: Coordinate, _ b: Coordinate) -> Double {
        let φ1 = a.latitude.radians, φ2 = b.latitude.radians
        let dλ = (b.longitude - a.longitude).radians
        let y = sin(dλ) * cos(φ2)
        let x = cos(φ1) * sin(φ2) - sin(φ1) * cos(φ2) * cos(dλ)
        return normalize(atan2(y, x) * 180 / .pi)
    }

    public static func project(_ point: Coordinate, _ segmentStart: Coordinate, _ segmentEnd: Coordinate) -> (t: Double, distance: Double, projected: Coordinate) {
        let k = earthRadius * .pi / 180
        let cosLat = cos(segmentStart.latitude.radians)
        let bx = (segmentEnd.longitude - segmentStart.longitude) * cosLat * k
        let by = (segmentEnd.latitude - segmentStart.latitude) * k
        let px = (point.longitude - segmentStart.longitude) * cosLat * k
        let py = (point.latitude - segmentStart.latitude) * k
        let len2 = bx * bx + by * by
        let t = len2 > 0 ? min(max((px * bx + py * by) / len2, 0), 1) : 0
        let distance = hypot(px - t * bx, py - t * by)
        let projected = Coordinate(
            latitude: segmentStart.latitude + t * (segmentEnd.latitude - segmentStart.latitude),
            longitude: segmentStart.longitude + t * (segmentEnd.longitude - segmentStart.longitude)
        )
        return (t, distance, projected)
    }

    public static func offset(_ c: Coordinate, north: Double, east: Double) -> Coordinate {
        let k = earthRadius * .pi / 180
        return Coordinate(
            latitude: c.latitude + north / k,
            longitude: c.longitude + east / (k * cos(c.latitude.radians))
        )
    }

    public static func angleDifference(_ a: Double, _ b: Double) -> Double {
        let d = abs(normalize(a) - normalize(b))
        return d > 180 ? 360 - d : d
    }

    public static func normalize(_ degrees: Double) -> Double {
        let r = degrees.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }
}

extension Double {
    var radians: Double { self * .pi / 180 }
}
