import MapKit
import MotoNavCore
import SwiftUI

enum NavCamera {
    struct Zoom {
        var base: Double
        var perMetrePerSecond: Double
        var max: Double

        static let watch = Zoom(base: 250, perMetrePerSecond: 15, max: 700)
        static let phone = Zoom(base: 500, perMetrePerSecond: 30, max: 1400)
    }

    static func camera(for s: NavSnapshot, speed: Double, zoom: Zoom = .watch) -> MapCamera {
        MapCamera(
            centerCoordinate: s.snappedCoordinate.clCoordinate,
            distance: min(max(zoom.base + max(speed, 0) * zoom.perMetrePerSecond, zoom.base), zoom.max),
            heading: s.displayHeading,
            pitch: 0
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
    private(set) var position: MapCameraPosition = .automatic
    private var last: NavSnapshot?

    mutating func update(_ s: NavSnapshot?, speed: Double) -> Bool {
        guard let s, NavCamera.shouldUpdate(from: last, to: s) else { return false }
        last = s
        position = .camera(NavCamera.camera(for: s, speed: speed, zoom: zoom))
        return true
    }
}
