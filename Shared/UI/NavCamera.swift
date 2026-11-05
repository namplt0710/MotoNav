import MapKit
import MotoNavCore
import SwiftUI

enum NavCamera {
    struct Zoom {
        var base: Double
        var perMetrePerSecond: Double
        var max: Double
        var pitch: Double = 0

        static let watch = Zoom(base: 250, perMetrePerSecond: 15, max: 700)
        // Nghiêng 3D giống app chỉ đường: thấy xa phía trước, nhà có khối.
        static let phone = Zoom(base: 450, perMetrePerSecond: 25, max: 1200, pitch: 55)
    }

    static func camera(for s: NavSnapshot, speed: Double, zoom: Zoom = .watch) -> MapCamera {
        MapCamera(
            centerCoordinate: s.snappedCoordinate.clCoordinate,
            distance: min(max(zoom.base + max(speed, 0) * zoom.perMetrePerSecond, zoom.base), zoom.max),
            heading: s.displayHeading,
            pitch: zoom.pitch
        )
    }

    static func shouldUpdate(from old: NavSnapshot?, to new: NavSnapshot) -> Bool {
        guard let old else { return true }
        return GeoMath.distance(old.snappedCoordinate, new.snappedCoordinate) > 3
            || GeoMath.angleDifference(old.displayHeading, new.displayHeading) > 5
    }

    static func overview(_ route: NavRoute) -> MapCameraPosition {
        let coords = route.coordinates
        guard let first = coords.first else { return .automatic }
        var minLat = first.latitude, maxLat = first.latitude, minLon = first.longitude, maxLon = first.longitude
        for c in coords {
            minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude); maxLon = max(maxLon, c.longitude)
        }
        let a = MKMapPoint(CLLocationCoordinate2D(latitude: maxLat, longitude: minLon))
        let b = MKMapPoint(CLLocationCoordinate2D(latitude: minLat, longitude: maxLon))
        var rect = MKMapRect(x: min(a.x, b.x), y: min(a.y, b.y), width: max(abs(b.x - a.x), 200), height: max(abs(b.y - a.y), 200))
        rect = rect.insetBy(dx: -rect.width * 0.15, dy: -rect.height * 0.15)
        return .rect(rect)
    }
}

struct NavCameraTracker {
    var zoom: NavCamera.Zoom = .watch
    var headingUp = true
    private(set) var position: MapCameraPosition = .automatic
    private var last: NavSnapshot?

    mutating func update(_ s: NavSnapshot?, speed: Double, center: Coordinate? = nil) -> Bool {
        guard let s, NavCamera.shouldUpdate(from: last, to: s) else { return false }
        last = s
        var camera = NavCamera.camera(for: s, speed: speed, zoom: zoom)
        if let center { camera.centerCoordinate = center.clCoordinate }
        if !headingUp {
            camera.heading = 0
            camera.pitch = 0
        }
        position = .camera(camera)
        return true
    }

    mutating func reset() {
        last = nil
    }
}

/// Vị trí và hướng mũi tên: bám tuyến khi đang trên tuyến, dùng GPS thô khi đã lệch xa.
struct NavArrow {
    static let snapLimit = 25.0

    let coordinate: Coordinate
    let heading: Double

    init?(snapshot: NavSnapshot?, fix: LocationFix?) {
        guard let s = snapshot else { return nil }
        if let fix, s.isOffRoute || s.distanceFromRoute > Self.snapLimit {
            coordinate = fix.coordinate
        } else {
            coordinate = s.snappedCoordinate
        }
        heading = s.displayHeading
    }
}
