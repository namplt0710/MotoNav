import Foundation
import Testing
@testable import MotoNavCore

struct RoutesClientTests {
    let origin = Coordinate(10.7725, 106.6980)

    @Test func buildsRequest() async throws {
        let http = try MockHTTP.fixture("routes_response")
        _ = try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: 45.4, to: testPlace)
        let r = try #require(http.lastRequest)
        #expect(r.url?.absoluteString == "https://routes.googleapis.com/directions/v2:computeRoutes")
        #expect(r.httpMethod == "POST")
        #expect(r.value(forHTTPHeaderField: "X-Goog-Api-Key") == "TEST_KEY")
        #expect(r.value(forHTTPHeaderField: "X-Ios-Bundle-Identifier") == "com.namplt.motonav")
        #expect(r.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(r.value(forHTTPHeaderField: "X-Goog-FieldMask") == "routes.distanceMeters,routes.duration,routes.warnings,routes.legs.steps.distanceMeters,routes.legs.steps.staticDuration,routes.legs.steps.polyline.encodedPolyline,routes.legs.steps.navigationInstruction")
        #expect(r.timeoutInterval == 15)
        let body = http.lastBody
        #expect(body.contains(#""travelMode":"TWO_WHEELER""#))
        #expect(body.contains(#""routingPreference":"TRAFFIC_AWARE""#))
        #expect(body.contains(#""languageCode":"vi""#))
        #expect(body.contains(#""heading":45"#))
        #expect(body.contains(#""placeId":"ChIJ1""#))
    }

    @Test func omitsHeadingWhenNil() async throws {
        let http = try MockHTTP.fixture("routes_response")
        _ = try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        #expect(!http.lastBody.contains("heading"))
    }

    @Test func usesLatLngWhenNoPlaceId() async throws {
        let http = try MockHTTP.fixture("routes_response")
        var place = testPlace
        place.id = ""
        _ = try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: nil, to: place)
        let httpBody = try #require(http.lastRequest?.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: httpBody) as? [String: Any])
        let destination = try #require(json["destination"] as? [String: Any])
        #expect(destination["placeId"] == nil)
        #expect(destination["location"] != nil)
    }

    @Test func parsesFixture() async throws {
        let http = try MockHTTP.fixture("routes_response")
        let route = try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        #expect(route.steps.count == 3)
        #expect(route.distanceMeters == 1234)
        #expect(route.durationSeconds == 1234)
        #expect(route.steps[1].durationSeconds == 95)
        #expect(route.steps[1].maneuver == .turnRight)
        #expect(route.steps[1].instruction == "Rẽ phải vào Nguyễn Huệ")
        #expect(route.steps[2].maneuver == .unspecified)
        #expect(route.steps[2].instruction == "")
        #expect(route.steps[2].distanceMeters == 0)
        #expect(route.warnings.count == 1)
        #expect(route.destination == testPlace)
        #expect(!PolylineCodec.decode(route.steps[0].encodedPolyline).isEmpty)
    }

    @Test func httpErrorMessage() async throws {
        let http = MockHTTP(status: 403, json: #"{"error":{"code":403,"message":"API key not valid","status":"PERMISSION_DENIED"}}"#)
        await #expect(throws: GoogleAPIError.http(status: 403, message: "API key not valid")) {
            try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        }
    }

    @Test func emptyRoutes() async throws {
        for json in [#"{"routes":[]}"#, "{}"] {
            await #expect(throws: GoogleAPIError.noRoute) {
                try await RoutesClient(config: testConfig, http: MockHTTP(json: json)).computeRoute(from: origin, heading: nil, to: testPlace)
            }
        }
    }

    @Test func missingKey() async throws {
        let http = try MockHTTP.fixture("routes_response")
        await #expect(throws: GoogleAPIError.missingAPIKey) {
            try await RoutesClient(config: GoogleConfig(apiKey: "", bundleIdentifier: "x"), http: http).computeRoute(from: origin, heading: nil, to: testPlace)
        }
        #expect(http.requests.isEmpty)
    }

    @Test func durationParsing() {
        #expect(GoogleDuration.seconds("95s") == 95)
        #expect(GoogleDuration.seconds("1234s") == 1234)
        #expect(GoogleDuration.seconds("12.6s") == 13)
        #expect(GoogleDuration.seconds(nil) == 0)
    }
}
