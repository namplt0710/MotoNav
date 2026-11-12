import Foundation

/// Hệ số giao thông: thời gian đi lúc này chia cho thời gian đi lúc đường vắng (cùng một nguồn, cùng điểm đầu/cuối).
public enum TrafficEstimate {
    public static let maxFactor = 3.0
    public static let jamThreshold = 1.15

    public static func factor(current: TimeInterval, freeFlow: TimeInterval) -> Double? {
        guard current > 0, freeFlow > 0, current.isFinite, freeFlow.isFinite else { return nil }
        return min(max(current / freeFlow, 1), maxFactor)
    }

    /// Thời điểm coi như đường vắng: 3 giờ sáng hôm sau.
    public static func offPeakDate(after now: Date, calendar: Calendar = .current) -> Date {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now.addingTimeInterval(86_400)
        return calendar.date(bySettingHour: 3, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }

    public static func isJam(_ factor: Double?) -> Bool {
        (factor ?? 1) >= jamThreshold
    }
}
