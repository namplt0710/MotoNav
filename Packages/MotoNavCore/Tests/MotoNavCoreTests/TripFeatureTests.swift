import Foundation
import Testing
@testable import MotoNavCore

struct TripFeatureTests {
    let origin = Coordinate(21.0000, 105.8000)
    let stop = Place(id: "s", name: "Cây xăng", address: "", coordinate: Coordinate(21.0045, 105.8000))
    let dest = Place(id: "d", name: "Nhà", address: "", coordinate: Coordinate(21.0045, 105.8048))

    /// Phản hồi Valhalla 2 chặng: đi bắc 500 m tới điểm dừng, rồi đi đông 500 m tới đích.
    private func twoLegResponse() -> Data {
        let leg1 = PolylineCodec.encode([origin, stop.coordinate], precision: 1e6)
        let leg2 = PolylineCodec.encode([stop.coordinate, dest.coordinate], precision: 1e6)
        func esc(_ s: String) -> String { s.replacingOccurrences(of: "\\", with: "\\\\") }
        let json = """
        {"trip":{"summary":{"length":1.0,"time":120},"legs":[
          {"shape":"\(esc(leg1))","maneuvers":[
            {"type":1,"instruction":"Head north.","verbal_transition_alert_instruction":"Head north.","street_names":["A"],"length":0.5,"time":60,"begin_shape_index":0,"end_shape_index":1},
            {"type":5,"instruction":"Arrive.","length":0,"time":0,"begin_shape_index":1,"end_shape_index":1}]},
          {"shape":"\(esc(leg2))","maneuvers":[
            {"type":1,"instruction":"Head east.","street_names":["B"],"length":0.5,"time":60,"begin_shape_index":0,"end_shape_index":1},
            {"type":4,"instruction":"Arrive.","length":0,"time":0,"begin_shape_index":1,"end_shape_index":1}]}
        ]},
        "alternates":[{"trip":{"summary":{"length":1.2,"time":150},"legs":[{"shape":"\(esc(PolylineCodec.encode([origin, dest.coordinate], precision: 1e6)))","maneuvers":[
            {"type":1,"instruction":"Go.","verbal_transition_alert_instruction":"Go northeast.","length":1.2,"time":150,"begin_shape_index":0,"end_shape_index":1},
            {"type":4,"length":0,"time":0,"begin_shape_index":1,"end_shape_index":1}]}]}}]}
        """
        return Data(json.utf8)
    }

    @Test func stopsBecomeWaypointStepsAndRequestHasThreeLocations() async throws {
        let http = MockHTTP(body: twoLegResponse())
        let dto = try await RoutesClient(config: testConfig, http: http).computeRoute(from: origin, heading: nil, to: dest, via: [stop])
        let sent = try #require(http.lastRequest?.httpBody)
        let body = try #require(try JSONSerialization.jsonObject(with: sent) as? [String: Any])
        #expect((body["locations"] as? [Any])?.count == 3)
        #expect(body["alternates"] == nil)
        #expect(dto.stops == [stop])
        #expect(dto.steps.map(\.maneuver) == [.depart, .waypoint, .depart])
        #expect(dto.steps[1].instruction == "Đến điểm dừng: Cây xăng")
        #expect(dto.steps[0].spokenEnglish == "Head north.")

        let route = NavRoute(dto: dto)
        #expect(route.stopDistances.count == 1)
        #expect(abs(route.stopDistances[0] - 500) < 5)
        #expect(route.remainingStops(after: 100) == [stop])
        #expect(route.remainingStops(after: 490).isEmpty)
    }

    @Test func alternatesParsedOnlyWithoutStops() async throws {
        let http = MockHTTP(body: twoLegResponse())
        let routes = try await RoutesClient(config: testConfig, http: http).computeRoutes(from: origin, heading: nil, to: dest)
        let sent = try #require(http.lastRequest?.httpBody)
        let body = try #require(try JSONSerialization.jsonObject(with: sent) as? [String: Any])
        #expect(body["alternates"] as? Int == 2)
        #expect(routes.count == 2)
        #expect(routes[1].durationSeconds == 150)
        #expect(routes[1].steps.first?.spokenEnglish == "Go northeast.")
    }

    @Test func oldRouteJSONWithoutStopsDecodes() throws {
        var json = try JSONSerialization.jsonObject(with: SyncCoding.encoder().encode(TestRoutes.lShapeDTO())) as! [String: Any]
        json.removeValue(forKey: "stops")
        let dto = try SyncCoding.decoder().decode(RouteDTO.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(dto.stops.isEmpty)
    }

    @Test func locateAlongRoute() {
        let route = TestRoutes.lShape()
        let near = GeoMath.offset(route.coordinates[0], north: 200, east: 30)
        let hit = route.locate(near)
        #expect(hit != nil)
        #expect(abs(hit!.along - 200) < 5)
        #expect(abs(hit!.offset - 30) < 3)
        #expect(route.locate(near, from: 600)!.along >= 500)
    }

    @Test func settingsDecodeOldJSONWithDefaults() throws {
        let old = #"{"earlyHapticDistance":150,"nowHapticDistance":25}"#
        let s = try JSONDecoder().decode(NavSettings.self, from: Data(old.utf8))
        #expect(s.earlyHapticDistance == 150)
        #expect(s.voiceEnabled)
        #expect(s.voiceLanguage == .vietnamese)
        #expect(s.voiceDevice == .phone)
        #expect(s.home == nil)
        let full = NavSettings(voiceEnabled: false, voiceLanguage: .english, voiceDevice: .watch, home: dest)
        #expect(try JSONDecoder().decode(NavSettings.self, from: JSONEncoder().encode(full)) == full)
    }

    @Test func voicePrompts() {
        let route = TestRoutes.lShape()
        var s = NavSnapshot()
        s.nextActionableStepIndex = route.steps.firstIndex { $0.maneuver.hapticKind != .none }
        s.distanceToNextActionable = 104
        let vi = VoicePrompts.text(for: .early(.left), route: route, snapshot: s, language: .vietnamese)
        #expect(vi?.hasPrefix("100 mét nữa, ") == true)
        let en = VoicePrompts.text(for: .early(.left), route: route, snapshot: s, language: .english)
        #expect(en?.hasPrefix("In 100 meters, ") == true)
        #expect(VoicePrompts.text(for: .rerouted, route: route, snapshot: s, language: .vietnamese) == "Đã tính lại tuyến.")
        #expect(VoicePrompts.spokenDistance(1240, .vietnamese) == "1 phẩy 2 ki lô mét")
        #expect(VoicePrompts.spokenDistance(2000, .english) == "2 kilometers")
        #expect(VoicePrompts.spokenDistance(10, .english) == "50 meters")
    }

    @Test func parkingSpotRoundTrip() throws {
        let p = ParkingSpot(coordinate: origin, savedAt: Date(timeIntervalSince1970: 5), placeName: "Vincom", note: "B2 cột 14", photoFileName: "parking.jpg")
        #expect(try JSONDecoder().decode(ParkingSpot.self, from: JSONEncoder().encode(p)) == p)
    }
}
