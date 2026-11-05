import Foundation
import Testing
@testable import MotoNavCore

struct PlacesClientTests {
    private func query(_ r: URLRequest) -> [String: String] {
        let items = URLComponents(url: r.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    @Test func autocompleteRequest() async throws {
        let http = try MockHTTP.fixture("autocomplete_response")
        _ = try await PlacesClient(config: testConfig, http: http).autocomplete("landmark 81", near: Coordinate(10.77, 106.70))
        let r = try #require(http.lastRequest)
        #expect(r.httpMethod == "GET")
        #expect(r.url?.path == "/geocoding/v2/autocomplete")
        #expect(r.value(forHTTPHeaderField: "Authorization") == "Stadia-Auth TEST_KEY")
        #expect(r.httpBody == nil)
        let q = query(r)
        #expect(q["text"] == "landmark 81")
        #expect(q["boundary.country"] == "VN")
        #expect(q["lang"] == "vi")
        #expect(q["focus.point.lat"] == "10.77")
        #expect(q["focus.point.lon"] == "106.7")
        #expect(q["api_key"] == nil)
    }

    @Test func autocompleteWithoutLocation() async throws {
        let http = try MockHTTP.fixture("autocomplete_response")
        _ = try await PlacesClient(config: testConfig, http: http).autocomplete("abc", near: nil)
        let q = query(try #require(http.lastRequest))
        #expect(q["focus.point.lat"] == nil)
    }

    @Test func parsesSuggestions() async throws {
        let http = try MockHTTP.fixture("autocomplete_response")
        let list = try await PlacesClient(config: testConfig, http: http).autocomplete("landmark", near: nil)
        #expect(list.count == 2)
        #expect(list[0] == PlaceSuggestion(placeId: "openstreetmap:venue:way/123", mainText: "Landmark 81", secondaryText: "Bình Thạnh, Hồ Chí Minh, Việt Nam", distanceMeters: 4320, coordinate: Coordinate(10.7950, 106.7218)))
        #expect(list[1].coordinate == nil)
        #expect(list[1].distanceMeters == nil)
        #expect(list[1].secondaryText == "")
    }

    @Test func placeFromSuggestionSkipsNetwork() async throws {
        let http = try MockHTTP.fixture("place_details_response")
        let client = PlacesClient(config: testConfig, http: http)
        let suggestion = PlaceSuggestion(placeId: "g1", mainText: "Chợ Bến Thành", secondaryText: "Quận 1", distanceMeters: nil, coordinate: Coordinate(10.7725, 106.698))
        let place = try await client.place(for: suggestion)
        #expect(place == Place(id: "g1", name: "Chợ Bến Thành", address: "Quận 1", coordinate: Coordinate(10.7725, 106.698)))
        #expect(http.requests.isEmpty)
    }

    @Test func detailsWhenCoordinateMissing() async throws {
        let http = try MockHTTP.fixture("place_details_response")
        let suggestion = PlaceSuggestion(placeId: "openstreetmap:venue:node/456", mainText: "Landmark Plaza", secondaryText: "", distanceMeters: nil)
        let place = try await PlacesClient(config: testConfig, http: http).place(for: suggestion)
        let r = try #require(http.lastRequest)
        #expect(r.url?.path == "/geocoding/v2/place_details")
        #expect(query(r)["ids"] == "openstreetmap:venue:node/456")
        #expect(query(r)["lang"] == "vi")
        #expect(place.id == "openstreetmap:venue:node/456")
        #expect(place.name == "Landmark Plaza")
        #expect(place.address == "5B Tôn Đức Thắng, Bến Nghé, Quận 1, Hồ Chí Minh")
        #expect(place.coordinate == Coordinate(10.7769, 106.7004))
    }

    @Test func detailsWithoutFeatures() async throws {
        await #expect(throws: APIError.self) {
            try await PlacesClient(config: testConfig, http: MockHTTP(json: #"{"features":[]}"#)).details(placeId: "x")
        }
    }

    @Test func geocodingErrorMessage() async throws {
        let http = MockHTTP(status: 400, json: #"{"geocoding":{"error":"text is required"}}"#)
        await #expect(throws: APIError.http(status: 400, message: "text is required")) {
            try await PlacesClient(config: testConfig, http: http).autocomplete("", near: nil)
        }
    }
}
