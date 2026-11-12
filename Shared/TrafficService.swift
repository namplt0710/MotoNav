import MapKit
import MotoNavCore

/// Ước lượng kẹt xe bằng ETA ô tô của Apple Maps: thời gian lúc này so với lúc đường vắng (3 giờ sáng).
enum TrafficService {
    static func factor(from: Coordinate, to: Coordinate, now: Date = .now) async -> Double? {
        do {
            let current = try await eta(from, to, departure: now)
            let freeFlow = try await eta(from, to, departure: TrafficEstimate.offPeakDate(after: now))
            let factor = TrafficEstimate.factor(current: current, freeFlow: freeFlow)
            AppLog.api.info("TRAFFIC now=\(Int(current))s offpeak=\(Int(freeFlow))s factor=\(factor ?? 0, format: .fixed(precision: 2))")
            return factor
        } catch {
            AppLog.api.error("Không lấy được giao thông: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private static func eta(_ from: Coordinate, _ to: Coordinate, departure: Date) async throws -> TimeInterval {
        let request = MKDirections.Request()
        request.source = MKMapItem(location: CLLocation(latitude: from.latitude, longitude: from.longitude), address: nil)
        request.destination = MKMapItem(location: CLLocation(latitude: to.latitude, longitude: to.longitude), address: nil)
        request.transportType = .automobile
        request.departureDate = departure
        return try await MKDirections(request: request).calculateETA().expectedTravelTime
    }
}
