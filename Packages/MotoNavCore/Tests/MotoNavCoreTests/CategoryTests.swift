import Foundation
import Testing
@testable import MotoNavCore

struct CategoryTests {
    let url = FileManager.default.temporaryDirectory.appending(path: "motonav-\(UUID().uuidString)/places.json")

    private func place(_ i: Int, lat: Double = 21.0) -> Place {
        Place(id: "p\(i)", name: "Nơi \(i)", address: "", coordinate: Coordinate(lat + Double(i) * 0.01, 105.8))
    }

    @Test func createAddRemoveDelete() async throws {
        let store = PlaceStore(url: url)
        #expect(await store.createCategory(name: "   ", symbol: "star", color: .red) == nil)
        let cat = try #require(await store.createCategory(name: " Quán ăn ", symbol: "fork.knife", color: .orange))
        #expect(cat.name == "Quán ăn")
        await store.setPlace(place(1), inCategory: cat.id, included: true)
        await store.setPlace(place(2), inCategory: cat.id, included: true)
        await store.setPlace(place(1), inCategory: cat.id, included: true)
        #expect(await store.categories.first?.places.map(\.id) == ["p1", "p2"])
        #expect(await store.categoryIDs(containing: place(2)) == [cat.id])
        await store.setPlace(place(2), inCategory: cat.id, included: false)
        #expect(await store.categories.first?.places.map(\.id) == ["p1"])
        await store.deleteCategory(id: cat.id)
        #expect(await store.categories.isEmpty)
    }

    @Test func importMergesByNameAndSkipsDuplicates() async throws {
        let store = PlaceStore(url: url)
        let first = try #require(await store.importPlaces([place(1), place(2)], intoCategoryNamed: "Want to go", symbol: "flag", color: .green))
        #expect(first.added == 2)
        var twin = place(1)
        twin.id = "other-source"
        let second = try #require(await store.importPlaces([twin, place(3)], intoCategoryNamed: "want to go", symbol: "flag", color: .green))
        #expect(second.categoryID == first.categoryID)
        #expect(second.added == 1)
        #expect(second.skipped == 1)
        #expect(await store.categories.count == 1)
    }

    @Test func oldFileWithoutCategoriesStillLoads() async throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let old = #"{"favorites":[{"id":"a","name":"A","address":"","coordinate":{"latitude":21,"longitude":105}}],"recents":[]}"#
        try Data(old.utf8).write(to: url)
        let store = PlaceStore(url: url)
        #expect(await store.favorites.map(\.id) == ["a"])
        #expect(await store.categories.isEmpty)
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    @Test func contextWithoutCategoriesDecodes() throws {
        let ctx = SyncContext(favorites: [], updatedAt: Date(timeIntervalSince1970: 5))
        var json = try JSONSerialization.jsonObject(with: ctx.encoded()) as! [String: Any]
        json.removeValue(forKey: "categories")
        let decoded = try SyncContext.decode(JSONSerialization.data(withJSONObject: json))
        #expect(decoded.categories.isEmpty)
    }

    @Test func trimmedFitsLimitAndKeepsFirstPlaces() throws {
        let places = (0..<400).map { place($0) }
        let ctx = SyncContext(categories: [PlaceCategory(name: "Nhiều", places: places), PlaceCategory(name: "Ít", places: [place(1)])], updatedAt: Date(timeIntervalSince1970: 1))
        #expect(try ctx.encoded().count > 20_000)
        let trimmed = ctx.trimmed(maxBytes: 20_000)
        #expect(try trimmed.encoded().count <= 20_000)
        let kept = trimmed.categories[0].places
        #expect(kept.count > 10 && kept.count < 400)
        #expect(kept.map(\.id) == places.prefix(kept.count).map(\.id))
        #expect(trimmed.categories[1].places.count == 1)
        let small = SyncContext(categories: [PlaceCategory(name: "A", places: [place(1)])], updatedAt: Date(timeIntervalSince1970: 1))
        #expect(small.trimmed() == small)
    }
}

struct GoogleTakeoutTests {
    @Test func savedPlacesNewAndLegacyFormats() throws {
        let json = #"""
        {"type":"FeatureCollection","features":[
          {"geometry":{"coordinates":[105.8542,21.0285],"type":"Point"},
           "properties":{"date":"2024-01-01","google_maps_url":"http://maps.google.com/?cid=123",
             "location":{"address":"Hoàn Kiếm, Hà Nội","name":"Hồ Gươm","country_code":"VN"}},"type":"Feature"},
          {"geometry":{"coordinates":[0,0],"type":"Point"},
           "properties":{"google_maps_url":"https://www.google.com/maps/search/10.7769,106.7009","location":{"name":"Chợ Bến Thành"}},"type":"Feature"},
          {"geometry":{"coordinates":[0,0],"type":"Point"},
           "properties":{"google_maps_url":"http://maps.google.com/?cid=999","location":{"name":"Không toạ độ"}},"type":"Feature"},
          {"type":"Feature","properties":{"Title":"Cũ","Location":{"Address":"Q1","Geo Coordinates":{"Latitude":"10.5","Longitude":"106.5"}}}}
        ]}
        """#
        let places = try GoogleTakeout.parseSavedPlaces(Data(json.utf8))
        #expect(places.map(\.name) == ["Hồ Gươm", "Chợ Bến Thành", "Không toạ độ", "Cũ"])
        #expect(places[0].coordinate == Coordinate(21.0285, 105.8542))
        #expect(places[0].address == "Hoàn Kiếm, Hà Nội")
        #expect(places[1].coordinate == Coordinate(10.7769, 106.7009))
        #expect(places[2].coordinate == nil)
        #expect(places[3].coordinate == Coordinate(10.5, 106.5))
        #expect(throws: GoogleTakeout.ParseError.self) { try GoogleTakeout.parseSavedPlaces(Data("[]".utf8)) }
    }

    @Test func listCSVWithQuotesAndBlankRows() throws {
        let csv = "\u{FEFF}Title,Note,URL,Tags,Comment\r\n,,,,\r\n\"Phở, Thìn\",\"ngon \"\"lắm\"\"\",https://www.google.com/maps/place/Pho/data=!4m2!3m1!1s0x0:0x1!3d21.0177!4d105.8517,,\r\nQuán không toạ độ,,https://www.google.com/maps/place/X/data=!4m2!3m1!1s0x0:0x2,,\r\n"
        let places = try GoogleTakeout.parseListCSV(Data(csv.utf8))
        #expect(places.map(\.name) == ["Phở, Thìn", "Quán không toạ độ"])
        #expect(places[0].coordinate == Coordinate(21.0177, 105.8517))
        #expect(places[1].coordinate == nil)
        #expect(throws: GoogleTakeout.ParseError.self) { try GoogleTakeout.parseListCSV(Data("a,b\n1,2".utf8)) }
    }

    @Test func genericGeoJSONAndLatLonCSV() throws {
        let geo = #"{"type":"FeatureCollection","features":[{"type":"Feature","geometry":{"type":"Point","coordinates":[106.7,10.77]},"properties":{"name":"Bún bò","address":"Q1","url":"https://maps.google.com/?cid=5"}}]}"#
        let a = try GoogleTakeout.parseSavedPlaces(Data(geo.utf8))
        #expect(a == [ImportedPlace(name: "Bún bò", address: "Q1", coordinate: Coordinate(10.77, 106.7), url: "https://maps.google.com/?cid=5")])
        let csv = "name,address,latitude,longitude\nCơm tấm,Q3,10.78,106.69\nKhông số,Q5,abc,\n"
        let b = try GoogleTakeout.parseListCSV(Data(csv.utf8))
        #expect(b.map(\.name) == ["Cơm tấm", "Không số"])
        #expect(b[0].coordinate == Coordinate(10.78, 106.69))
        #expect(b[0].address == "Q3")
        #expect(b[1].coordinate == nil)
    }

    @Test func coordinatesFromURLs() {
        #expect(GoogleTakeout.coordinate(fromMapsURL: "https://www.google.com/maps/@21.03,105.85,15z") == Coordinate(21.03, 105.85))
        #expect(GoogleTakeout.coordinate(fromMapsURL: "https://maps.google.com/?q=10.1,106.2") == Coordinate(10.1, 106.2))
        #expect(GoogleTakeout.coordinate(fromMapsURL: "https://www.google.com/maps/search/21.0%2C+105.8") == Coordinate(21.0, 105.8))
        #expect(GoogleTakeout.coordinate(fromMapsURL: "https://maps.google.com/?cid=1") == nil)
        #expect(GoogleTakeout.coordinate(fromMapsURL: "https://www.google.com/maps/@0.0,0.0,3z") == nil)
    }

    @Test func importedPlaceIDIsStable() {
        let a = ImportedPlace(name: "A", url: "http://x").place(at: Coordinate(1, 2))
        let b = ImportedPlace(name: "A", url: "http://x").place(at: Coordinate(1, 2))
        #expect(a.id == b.id)
        #expect(a.id.hasPrefix("google:"))
    }
}

struct TrafficTests {
    @Test func factorClampedAndJam() {
        #expect(TrafficEstimate.factor(current: 600, freeFlow: 600) == 1)
        #expect(TrafficEstimate.factor(current: 500, freeFlow: 600) == 1)
        #expect(TrafficEstimate.factor(current: 6000, freeFlow: 600) == TrafficEstimate.maxFactor)
        #expect(TrafficEstimate.factor(current: 0, freeFlow: 600) == nil)
        #expect(TrafficEstimate.isJam(1.3))
        #expect(!TrafficEstimate.isJam(1.05))
        #expect(!TrafficEstimate.isJam(nil))
    }

    @Test func offPeakIsThreeAMNextDay() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 13, hour: 17, minute: 30))!
        let off = TrafficEstimate.offPeakDate(after: now, calendar: cal)
        #expect(cal.dateComponents([.day, .hour, .minute], from: off) == DateComponents(day: 14, hour: 3, minute: 0))
    }

    @Test func engineScalesRemainingTime() {
        let route = TestRoutes.lShape()
        var plain = NavigationEngine(route: route)
        var jammed = NavigationEngine(route: route)
        jammed.durationScale = 2
        let fix = LocationFix(coordinate: route.coordinates[0], horizontalAccuracy: 5, course: -1, speed: 0, timestamp: Date(timeIntervalSince1970: 100))
        let a = plain.update(fix), b = jammed.update(fix)
        #expect(a.remainingSeconds > 0)
        #expect(abs(b.remainingSeconds - a.remainingSeconds * 2) < 0.001)
        #expect(NavFormatters.trafficNote(baseSeconds: 600, factor: 1.5) == "Kẹt xe, chậm hơn khoảng 5 phút")
        #expect(NavFormatters.trafficNote(baseSeconds: 600, factor: 1.02) == "Giao thông thông thoáng")
    }
}
