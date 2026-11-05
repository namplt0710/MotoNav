public struct NavSettings: Codable, Hashable, Sendable {
    public static let earlyRange = 50...300

    public var earlyHapticDistance: Int
    public var nowHapticDistance: Int

    public init(earlyHapticDistance: Int = 100, nowHapticDistance: Int = 25) {
        self.earlyHapticDistance = min(max(earlyHapticDistance, Self.earlyRange.lowerBound), Self.earlyRange.upperBound)
        self.nowHapticDistance = nowHapticDistance
    }
}
