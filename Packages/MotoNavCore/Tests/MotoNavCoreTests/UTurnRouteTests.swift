import Foundation
import Testing
@testable import MotoNavCore

struct UTurnRouteTests {
    private func route() throws -> NavRoute {
        let data = try Fixture.data("hanoi_uturn_route")
        let response = try JSONDecoder().decode(ValhallaRouteResponse.self, from: data)
        let dest = Place(id: "d", name: "98A Ngụy Như Kon Tum", address: "", coordinate: Coordinate(21.001355, 105.804682))
        return NavRoute(dto: try RoutesClient.makeRoute(response, destination: dest))
    }

    @Test(arguments: [8.0, 20.0])
    func followingRouteNeverGoesOffRoute(speed: Double) throws {
        let route = try route()
        var engine = NavigationEngine(route: route)
        var d = 0.0, t = 0.0
        var problems: [String] = []
        while d <= route.totalDistance {
            let s = engine.update(onRoute(route, d, t: t))
            if s.isOffRoute || abs(s.progressMeters - d) > 25 {
                problems.append(String(format: "d=%.0f progress=%.0f off=%@ dist=%.0f", d, s.progressMeters, s.isOffRoute ? "Y" : "N", s.distanceFromRoute))
            }
            d += speed
            t += 1
        }
        #expect(problems.isEmpty, "\(problems.prefix(8))")
    }
}
