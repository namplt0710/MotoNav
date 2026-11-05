import ActivityKit
import Foundation

nonisolated struct NavActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var symbolName: String
        var instruction: String
        var distanceToManeuver: Int
        var remainingMeters: Int
        var eta: Date
        var isRerouting: Bool
    }

    var destinationName: String
}
