import Foundation
import Testing
@testable import MotoNavCore

struct PlacesClientTests {
    @Test func autocompleteRequest() async throws {
        let http = try MockHTTP.fixture("autocomplete_response")
        _ = try await PlacesClient(config: testConfig, http: http).autocomplete("landmark", near: Coordinate(10.77, 106.70), sessionToken: "tok")
        let r = try #require(http.lastRequest)
        #expect(r.url == PlacesClient.autocompleteURL)
        #expect(r.httpMethod == "POST")
        #expect(r.value(forHTTPHeaderField: "X-Ios-Bundle-Identifier") == "com.namplt.motonav")
        let httpBody = try #require(r.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: httpBody) as? [String: Any])
        #expect(json["input"] as? String == "landmark")
        #expect(json["sessionToken"] as? String == "tok")
        #expect(json["includedRegionCodes"] as? [String] == ["vn"])
        #expect(json["regionCode"] as? String == "vn")
        #expect(json["languageCode"] as? String == "vi")
        let circle = try #require((json["locationBias"] as? [String: Any])?["circle"] as? [String: Any])
        #expect(circle["radius"] as? Double == 30000)
        #expect(json["origin"] != nil)
    }

    @Test func autocompleteWithoutLocation() async throws {
        let http = try MockHTTP.fixture("autocomplete_response")
        _ = try await PlacesClient(config: testConfig, http: http).autocomplete("abc", near: nil, sessionToken: "tok")
        #expect(!http.lastBody.contains("locationBias"))
        #expect(!http.lastBody.contains("origin"))
    }

    @Test func parsesSuggestions() async throws {
        let http = try MockHTTP.fixture("autocomplete_response")
        let list = try await PlacesClient(config: testConfig, http: http).autocomplete("landmark", near: nil, sessionToken: "tok")
        #expect(list.count == 2)
        #expect(list[0] == PlaceSuggestion(placeId: "ChIJ1", mainText: "Landmark 81", secondaryText: "Điện Biên Phủ, Bình Thạnh, Hồ Chí Minh", distanceMeters: 4300))
        #expect(list[1].secondaryText == "")
        #expect(list[1].distanceMeters == nil)
    }

    @Test func details() async throws {
        let http = try MockHTTP.fixture("place_details_response")
        let place = try await PlacesClient(config: testConfig, http: http).details(placeId: "ChIJ1", sessionToken: "tok")
        let r = try #require(http.lastRequest)
        #expect(r.httpMethod == "GET")
        #expect(r.url?.absoluteString == "https://places.googleapis.com/v1/places/ChIJ1?languageCode=vi&sessionToken=tok")
        #expect(r.value(forHTTPHeaderField: "X-Goog-FieldMask") == "id,displayName,formattedAddress,location")
        #expect(place.id == "ChIJ1")
        #expect(place.name == "Landmark 81")
        #expect(place.address.hasPrefix("720A Điện Biên Phủ"))
        #expect(place.coordinate == Coordinate(10.7950, 106.7218))
    }
}
