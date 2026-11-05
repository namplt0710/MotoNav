import Testing
@testable import MotoNavCore

struct NavRouteTests {
    @Test func joinsStepsWithoutDuplicates() {
        let dto = TestRoutes.lShapeDTO()
        let route = NavRoute(dto: dto)
        let step0 = PolylineCodec.decode(dto.steps[0].encodedPolyline)
        let step1 = PolylineCodec.decode(dto.steps[1].encodedPolyline)
        #expect(route.coordinates.count == step0.count + step1.count - 1)
        for i in 1..<route.coordinates.count {
            #expect(GeoMath.distance(route.coordinates[i - 1], route.coordinates[i]) > 0.5)
        }
    }

    @Test func stepStartDistances() {
        let route = TestRoutes.lShape()
        #expect(route.stepStartIndex.count == 2)
        #expect(route.stepStartIndex[0] == 0)
        #expect(route.stepStartDistance[0] == 0)
        #expect(abs(route.stepStartDistance[1] - 500) < 2)
        #expect(route.stepStartDistance[1] == route.cumulative[route.stepStartIndex[1]])
        #expect(abs(route.totalDistance - 800) < 3)
        #expect(route.totalDistance == route.cumulative.last)
        #expect(route.cumulative.count == route.coordinates.count)
    }

    @Test func stepLookup() {
        let route = TestRoutes.lShape()
        #expect(route.stepIndex(atProgress: 100) == 0)
        #expect(route.stepIndex(atProgress: 650) == 1)
        #expect(abs(route.stepLength(1) - 300) < 3)
    }

    @Test func emptyRouteFallsBackToDestination() {
        let dto = RouteDTO(destination: Place(id: "x", name: "x", address: "", coordinate: Coordinate(1, 2)), distanceMeters: 0, durationSeconds: 0, steps: [])
        let route = NavRoute(dto: dto)
        #expect(route.coordinates == [Coordinate(1, 2)])
        #expect(route.totalDistance == 0)
    }
}
