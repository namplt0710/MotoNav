import Foundation
import Testing
@testable import MotoNavCore

struct NavFormattersTests {
    @Test(arguments: [
        (7.0, "10 m"), (87, "90 m"), (949, "950 m"), (951, "1 km"), (1234, "1,2 km"),
        (12_345, "12 km"), (0, "0 m"), (4321, "4,3 km"), (9_990, "10 km"), (2_000, "2 km"),
    ])
    func distance(meters: Double, expected: String) {
        #expect(NavFormatters.distance(meters) == expected)
    }

    @Test func eta() {
        let tz = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(NavFormatters.eta(date, timeZone: tz) == "05:13")
        #expect(NavFormatters.eta(date, timeZone: TimeZone(identifier: "UTC")!) == "22:13")
    }

    @Test(arguments: [(754, "13 phút"), (3900, "1 giờ 5 phút"), (3600, "1 giờ"), (20, "1 phút"), (0, "0 phút")])
    func duration(seconds: Int, expected: String) {
        #expect(NavFormatters.duration(seconds) == expected)
    }
}
