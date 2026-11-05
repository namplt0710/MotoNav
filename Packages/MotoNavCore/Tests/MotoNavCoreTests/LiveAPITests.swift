import Foundation
import Testing
@testable import MotoNavCore

private let liveKey = ProcessInfo.processInfo.environment["STADIA_API_KEY"]

@Suite(.enabled(if: liveKey?.isEmpty == false, "Cần biến môi trường STADIA_API_KEY"))
struct LiveAPITests {
    let config = StadiaConfig(apiKey: liveKey ?? "")
    let benThanh = Coordinate(10.7725, 106.6980)

    private func place(_ c: Coordinate, _ name: String) -> Place {
        Place(id: "", name: name, address: "", coordinate: c)
    }

    @Test func benThanhToBinhThanh() async throws {
        let route = try await RoutesClient(config: config).computeRoute(from: benThanh, heading: nil, to: place(Coordinate(10.7950, 106.7218), "Bình Thạnh"))
        #expect((2000...10000).contains(route.distanceMeters))
        #expect(route.steps.count > 3)
        #expect(route.steps.contains { $0.maneuver.hapticKind == .left || $0.maneuver.hapticKind == .right })
    }

    @Test func benThanhToLongThanhAvoidsExpressway() async throws {
        let route = try await RoutesClient(config: config).computeRoute(from: benThanh, heading: nil, to: place(Coordinate(10.7801, 106.9512), "Long Thành"))
        for (i, step) in route.steps.enumerated() {
            print("[\(i)] \(step.maneuver.rawValue) \(step.distanceMeters)m: \(step.instruction)")
        }
        #expect(!route.warnings.contains { $0.contains("cao tốc") })
        #expect(!route.steps.contains { $0.instruction.localizedCaseInsensitiveContains("cao tốc") || $0.instruction.contains("CT.") })
    }

    @Test func autocompleteFindsBenThanh() async throws {
        let client = PlacesClient(config: config)
        let list = try await client.autocomplete("chợ Bến Thành", near: benThanh)
        for s in list { print("\(s.mainText) — \(s.secondaryText) — \(s.distanceMeters.map(String.init) ?? "-") m — \(s.coordinate.map { "\($0.latitude),\($0.longitude)" } ?? "no coord")") }
        let first = try #require(list.first)
        let place = try await client.place(for: first)
        #expect(GeoMath.distance(place.coordinate, benThanh) < 3000)
    }
}
