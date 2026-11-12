import Foundation

public enum NavFormatters {
    public static func distance(_ meters: Double) -> String {
        let m = max(meters, 0)
        if m < 950 {
            return "\(Int((m / 10).rounded()) * 10) m"
        }
        if m >= 10_000 {
            return "\(Int((m / 1000).rounded())) km"
        }
        let tenths = Int((m / 100).rounded())
        return tenths % 10 == 0 ? "\(tenths / 10) km" : "\(tenths / 10),\(tenths % 10) km"
    }

    public static func distance(_ meters: Int) -> String {
        distance(Double(meters))
    }

    public static func eta(_ date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    public static func duration(_ seconds: Double) -> String {
        let minutes = max(Int((seconds / 60).rounded()), seconds > 0 ? 1 : 0)
        if minutes < 60 { return "\(minutes) phút" }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "\(h) giờ" : "\(h) giờ \(m) phút"
    }

    public static func duration(_ seconds: Int) -> String {
        duration(Double(seconds))
    }

    public static func routeSummary(_ route: RouteDTO, trafficFactor: Double? = nil) -> String {
        let seconds = Double(route.durationSeconds) * max(trafficFactor ?? 1, 1)
        return "\(duration(seconds)) · \(distance(route.distanceMeters))"
    }

    public static func trafficNote(baseSeconds: Double, factor: Double?) -> String {
        guard let factor else { return "Chưa có dữ liệu giao thông" }
        let extra = baseSeconds * (factor - 1)
        guard TrafficEstimate.isJam(factor), extra >= 60 else { return "Giao thông thông thoáng" }
        return "Kẹt xe, chậm hơn khoảng \(duration(extra))"
    }
}
