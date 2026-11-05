import MotoNavCore
import OSLog

nonisolated enum AppLog {
    static let subsystem = "com.namplt.motonav"
    static let nav = Logger(subsystem: subsystem, category: "nav")
    static let haptic = Logger(subsystem: subsystem, category: "haptic")
    static let sync = Logger(subsystem: subsystem, category: "sync")
    static let api = Logger(subsystem: subsystem, category: "api")

    static func logRoute(_ route: NavRoute) {
        let polyline = PolylineCodec.encode(route.coordinates)
        nav.info("ROUTE_POLYLINE \(polyline, privacy: .public)")
    }
}
