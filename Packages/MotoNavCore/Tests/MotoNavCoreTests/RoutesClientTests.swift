import Foundation
import Testing
@testable import MotoNavCore

struct RoutesClientTests {
    let origin = Coordinate(10.7725, 106.6980)

    private func body(_ http: MockHTTP) throws -> [String: Any] {
        let data = try #require(http.lastRequest?.httpBody)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test func buildsRequest() async throws {
        let http = try MockHTTP.fixture("valhalla_route_response")
        _ = try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: 45.4, to: testPlace)
        let r = try #require(http.lastRequest)
        #expect(r.url?.absoluteString == "https://api.stadiamaps.com/route/v1")
        #expect(r.httpMethod == "POST")
        #expect(r.value(forHTTPHeaderField: "Authorization") == "Stadia-Auth TEST_KEY")
        #expect(r.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(r.url?.query == nil)
        #expect(r.timeoutInterval == 15)

        let json = try body(http)
        #expect(json["costing"] as? String == "motorcycle")
        #expect(json["language"] == nil)
        #expect(json["units"] as? String == "kilometers")
        let options = try #require((json["costing_options"] as? [String: Any])?["motorcycle"] as? [String: Any])
        #expect(options["use_highways"] as? Double == 0)
        #expect(options["top_speed"] as? Int == 35)
        let locations = try #require(json["locations"] as? [[String: Any]])
        #expect(locations.count == 2)
        #expect(locations[0]["lat"] as? Double == 10.7725)
        #expect(locations[0]["heading"] as? Int == 45)
        #expect(locations[0]["type"] as? String == "break")
        #expect(locations[1]["lat"] as? Double == 10.7950)
        #expect(locations[1]["heading"] == nil)
    }

    @Test func omitsHeadingWhenNil() async throws {
        let http = try MockHTTP.fixture("valhalla_route_response")
        _ = try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        #expect(!http.lastBody.contains("heading"))
    }

    @Test func customBaseURL() async throws {
        let http = try MockHTTP.fixture("valhalla_route_response")
        let config = StadiaConfig(apiKey: "K", baseURL: URL(string: "https://api-eu.stadiamaps.com")!)
        _ = try await RoutesClient(config: config, http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        #expect(http.lastRequest?.url?.absoluteString == "https://api-eu.stadiamaps.com/route/v1")
    }

    @Test func parsesRealValhallaResponse() async throws {
        let http = try MockHTTP.fixture("valhalla_route_response")
        let dto = try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        #expect(dto.steps.count == 15)
        #expect(dto.steps.first?.maneuver == .depart)
        #expect(dto.steps[0].instruction == "Đi về hướng đông nam trên Phan Chu Trinh")
        #expect(dto.steps[1].maneuver == .turnRight)
        #expect(dto.steps[1].instruction == "Rẽ phải vào Lê Lai")
        #expect(dto.steps[1].distanceMeters == 147)
        #expect(dto.steps[1].durationSeconds == 14)
        #expect(dto.steps[2].maneuver == .turnSlightRight)
        #expect(dto.steps[2].instruction == "Rẽ chếch phải vào Phạm Hồng Thái")
        #expect(dto.steps[3].instruction == "Vào Ngã sáu Phù Đổng, ra ở lối thứ 2 vào Cách Mạng Tháng Tám")
        #expect(dto.steps[4].instruction == "Ra khỏi vòng xoay vào Cách Mạng Tháng Tám")
        #expect(dto.steps[12].instruction == "Rẽ phải")
        #expect(dto.steps.allSatisfy { !$0.instruction.contains("onto") && !$0.instruction.isEmpty })
        #expect(dto.steps.contains { $0.maneuver == .uturnLeft })
        #expect(dto.steps.contains { $0.maneuver == .roundaboutRight })
        #expect(dto.distanceMeters == 7085)
        #expect(dto.durationSeconds == 519)
        #expect(dto.warnings.isEmpty)
        #expect(dto.destination == testPlace)

        let route = NavRoute(dto: dto)
        #expect(abs(route.totalDistance - 7085) < 80)
        #expect(abs(route.stepStartDistance[2] - 218) < 10)
        #expect(GeoMath.distance(route.coordinates[0], origin) < 100)
        #expect(GeoMath.distance(route.coordinates.last!, testPlace.coordinate) < 150)
    }

    @Test func highwayWarning() throws {
        let json = #"{"trip":{"summary":{"length":1,"time":60,"has_highway":true},"legs":[{"shape":"","maneuvers":[{"type":1,"instruction":"Đi","length":1,"time":60,"begin_shape_index":0,"end_shape_index":0}]}]}}"#
        let response = try JSONDecoder().decode(ValhallaRouteResponse.self, from: Data(json.utf8))
        let dto = try RoutesClient.makeRoute(response, destination: testPlace)
        #expect(dto.warnings.contains { $0.contains("cao tốc") })
    }

    @Test(arguments: [442, 171, 154])
    func noRouteErrors(code: Int) async throws {
        let http = MockHTTP(status: 400, json: #"{"error_code":\#(code),"error":"No path could be found for input","status_code":400,"status":"Bad Request"}"#)
        await #expect(throws: APIError.noRoute) {
            try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        }
    }

    @Test func stadiaErrorFormats() async throws {
        let auth = MockHTTP(status: 401, json: #"{ "error": "No valid authentication provided." }"#)
        await #expect(throws: APIError.http(status: 401, message: "No valid authentication provided.")) {
            try await RoutesClient(config: testConfig, http: auth).computeRoute(from: origin, heading: nil, to: testPlace)
        }
        let bad = MockHTTP(status: 400, json: #"{"error":{"reason":"Unsupported language"}}"#)
        await #expect(throws: APIError.http(status: 400, message: "Unsupported language")) {
            try await RoutesClient(config: testConfig, http: bad).computeRoute(from: origin, heading: nil, to: testPlace)
        }
    }

    @Test func httpErrorMessage() async throws {
        let http = MockHTTP(status: 401, json: #"{"message":"Invalid API key"}"#)
        await #expect(throws: APIError.http(status: 401, message: "Invalid API key")) {
            try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        }
    }

    @Test func emptyTrip() async throws {
        for json in [#"{"trip":{"legs":[]}}"#, "{}", #"{"trip":{"legs":[{"maneuvers":[{"type":4}]}]}}"#] {
            await #expect(throws: APIError.noRoute) {
                try await RoutesClient(config: testConfig, http: MockHTTP(json: json)).computeRoute(from: origin, heading: nil, to: testPlace)
            }
        }
    }

    @Test func missingKey() async throws {
        let http = try MockHTTP.fixture("valhalla_route_response")
        await #expect(throws: APIError.missingAPIKey) {
            try await RoutesClient(config: StadiaConfig(apiKey: ""), http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        }
        #expect(http.requests.isEmpty)
    }

    @Test func valhallaManeuverTypes() {
        let expected: [Int: Maneuver?] = [
            1: .depart, 2: .depart, 4: nil, 5: nil, 6: nil, 7: .nameChange, 8: .straight,
            9: .turnSlightRight, 10: .turnRight, 11: .turnSharpRight, 12: .uturnRight, 13: .uturnLeft,
            14: .turnSharpLeft, 15: .turnLeft, 16: .turnSlightLeft, 18: .rampRight, 21: .rampLeft,
            23: .forkRight, 24: .forkLeft, 25: .merge, 26: .roundaboutRight, 27: .unspecified, 28: .ferry, 99: .unspecified,
        ]
        for (type, maneuver) in expected {
            #expect(Maneuver(valhallaType: type) == maneuver, "type \(type)")
        }
    }
}

struct RealRouteNavigationTests {
    @Test func cuesAlongRealRoute() async throws {
        let http = try MockHTTP.fixture("valhalla_route_response")
        let dto = try await RoutesClient(config: testConfig, http: http).computeRoute(from: Coordinate(10.7725, 106.6980), heading: nil, to: testPlace)
        let route = NavRoute(dto: dto)
        var engine = NavigationEngine(route: route)
        var policy = HapticPolicy()
        var cues: [HapticCue] = []
        var d = 0.0, t = 0.0
        while d <= route.totalDistance + 10 {
            let s = engine.update(onRoute(route, d, t: t))
            #expect(!s.isOffRoute)
            cues += policy.cues(for: s, settings: NavSettings())
            d += 10
            t += 1.5
        }
        #expect(cues.first == .early(.right))
        #expect(cues.last == .arrived)
        #expect(cues.filter { $0 == .arrived }.count == 1)
        #expect(cues.contains(.now(.right)))
        let actionable = dto.steps.dropFirst().filter { $0.maneuver.hapticKind != .none }.count
        #expect(cues.filter { if case .now = $0 { true } else { false } }.count == actionable)
    }
}
