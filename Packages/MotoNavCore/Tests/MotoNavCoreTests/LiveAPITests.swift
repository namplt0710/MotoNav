import Foundation
import Testing
@testable import MotoNavCore

private let liveKey = ProcessInfo.processInfo.environment["GOOGLE_API_KEY"]

@Suite(.enabled(if: liveKey?.isEmpty == false, "Cần biến môi trường GOOGLE_API_KEY"))
struct LiveAPITests {
    let client = RoutesClient(config: GoogleConfig(apiKey: liveKey ?? "", bundleIdentifier: "com.namplt.motonav"))
    let benThanh = Coordinate(10.7725, 106.6980)

    private func place(_ c: Coordinate, _ name: String) -> Place {
        Place(id: "", name: name, address: "", coordinate: c)
    }

    @Test func benThanhToBinhThanh() async throws {
        let route = try await client.computeRoute(from: benThanh, heading: nil, to: place(Coordinate(10.7950, 106.7218), "Bình Thạnh"))
        #expect((2000...10000).contains(route.distanceMeters))
        #expect(route.steps.count > 3)
    }

    @Test func benThanhToLongThanhAvoidsExpressway() async throws {
        let route = try await client.computeRoute(from: benThanh, heading: nil, to: place(Coordinate(10.7801, 106.9512), "Long Thành"))
        for (i, step) in route.steps.enumerated() {
            print("[\(i)] \(step.maneuver.rawValue) \(step.distanceMeters)m: \(step.instruction)")
        }
        #expect(!route.steps.contains { $0.instruction.localizedCaseInsensitiveContains("Cao tốc") })
    }
}
