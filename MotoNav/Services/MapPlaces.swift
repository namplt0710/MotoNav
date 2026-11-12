import MapKit
import MotoNavCore
import SwiftUI

nonisolated enum NearbyKind: String, CaseIterable, Identifiable, Sendable {
    case gas, food, cafe, parking, repair, atm, health

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gas: "Cây xăng"
        case .food: "Ăn uống"
        case .cafe: "Cà phê"
        case .parking: "Gửi xe"
        case .repair: "Sửa xe"
        case .atm: "ATM"
        case .health: "Y tế"
        }
    }

    var symbol: String {
        switch self {
        case .gas: "fuelpump.fill"
        case .food: "fork.knife"
        case .cafe: "cup.and.saucer.fill"
        case .parking: "parkingsign"
        case .repair: "wrench.and.screwdriver.fill"
        case .atm: "banknote.fill"
        case .health: "cross.case.fill"
        }
    }

    fileprivate var categories: [MKPointOfInterestCategory] {
        switch self {
        case .gas: [.gasStation]
        case .food: [.restaurant, .bakery, .foodMarket]
        case .cafe: [.cafe]
        case .parking: [.parking]
        case .repair: []
        case .atm: [.atm, .bank]
        case .health: [.pharmacy, .hospital]
        }
    }

    /// Apple ít gắn nhãn tiệm sửa xe máy ở Việt Nam nên tìm theo từ khoá.
    fileprivate var query: String? {
        self == .repair ? "sửa xe máy" : nil
    }
}

struct NearbyResult: Identifiable, Hashable {
    let place: Place
    let distance: Double
    var id: String { place.id }
}

enum MapPlaces {
    static let nearbyRadius: CLLocationDistance = 2000

    static func nearby(_ kind: NearbyKind, around center: Coordinate) async throws -> [NearbyResult] {
        let search: MKLocalSearch
        if let query = kind.query {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.region = MKCoordinateRegion(center: center.clCoordinate, latitudinalMeters: nearbyRadius * 2, longitudinalMeters: nearbyRadius * 2)
            request.resultTypes = .pointOfInterest
            search = MKLocalSearch(request: request)
        } else {
            let request = MKLocalPointsOfInterestRequest(center: center.clCoordinate, radius: nearbyRadius)
            request.pointOfInterestFilter = MKPointOfInterestFilter(including: kind.categories)
            search = MKLocalSearch(request: request)
        }
        let items = try await results(of: search)
        return items
            .map { item in
                let place = place(from: item, fallbackName: kind.title)
                return NearbyResult(place: place, distance: GeoMath.distance(center, place.coordinate))
            }
            .filter { $0.distance <= nearbyRadius * 1.5 }
            .sorted { $0.distance < $1.distance }
            .prefix(15)
            .map { $0 }
    }

    /// Địa điểm tại một điểm bất kỳ trên bản đồ; không tra được địa chỉ thì vẫn trả về điểm đó.
    static func place(at coordinate: Coordinate) async -> Place {
        let fallback = Place(id: pinID(coordinate), name: "Điểm đã chọn", address: coordinateText(coordinate), coordinate: coordinate)
        guard let request = MKReverseGeocodingRequest(location: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)),
              let item = try? await request.mapItems.first else { return fallback }
        let address = item.address?.shortAddress ?? item.address?.fullAddress ?? fallback.address
        let name = item.name.flatMap { $0.isEmpty ? nil : $0 } ?? address
        return Place(id: fallback.id, name: name, address: name == address ? coordinateText(coordinate) : address, coordinate: coordinate)
    }

    static func place(for feature: MapFeature) async -> Place {
        let coordinate = Coordinate(feature.coordinate)
        let name = feature.title ?? "Địa điểm"
        if let item = try? await MKMapItemRequest(feature: feature).mapItem {
            return place(from: item, fallbackName: name)
        }
        return Place(id: pinID(coordinate), name: name, address: "", coordinate: coordinate)
    }

    /// MapKit báo lỗi khi không có kết quả nào; coi đó là danh sách trống.
    static func results(of search: MKLocalSearch) async throws -> [MKMapItem] {
        do {
            return try await search.start().mapItems
        } catch let error as MKError where error.code == .placemarkNotFound {
            return []
        } catch {
            AppLog.api.error("Tìm địa điểm MapKit lỗi: \(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    static func place(from item: MKMapItem, fallbackName: String) -> Place {
        let coordinate = Coordinate(item.location.coordinate)
        let id = item.identifier.map { "apple:\($0.rawValue)" } ?? pinID(coordinate)
        let address = item.address?.shortAddress ?? item.address?.fullAddress ?? ""
        return Place(id: id, name: item.name ?? fallbackName, address: address, coordinate: coordinate)
    }

    private static func pinID(_ c: Coordinate) -> String {
        String(format: "pin:%.5f,%.5f", c.latitude, c.longitude)
    }

    private static func coordinateText(_ c: Coordinate) -> String {
        String(format: "%.5f, %.5f", c.latitude, c.longitude)
    }
}

extension Place {
    func with(address: String) -> Place {
        var copy = self
        if copy.address.isEmpty { copy.address = address }
        return copy
    }
}

struct AlongRouteResult: Identifiable, Hashable {
    let place: Place
    /// Còn bao nhiêu mét dọc tuyến tính từ vị trí hiện tại.
    let ahead: Double
    /// Lệch khỏi tuyến bao nhiêu mét.
    let offset: Double
    var id: String { place.id }
}

extension MapPlaces {
    static let alongRouteAhead = 8_000.0
    static let alongRouteMaxOffset = 300.0

    /// Địa điểm nằm sát đoạn tuyến phía trước (tối đa 8 km), xếp theo thứ tự sẽ đi qua.
    static func alongRoute(_ kind: NearbyKind, route: NavRoute, progress: Double) async throws -> [AlongRouteResult] {
        let end = min(progress + alongRouteAhead, route.totalDistance)
        guard end > progress else { return [] }
        var minLat = 90.0, maxLat = -90.0, minLon = 180.0, maxLon = -180.0
        var d = progress
        while d <= end {
            let c = route.coordinate(atDistance: d)
            minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude); maxLon = max(maxLon, c.longitude)
            d += 200
        }
        let pad = 0.004, minSpan = 0.02
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max(maxLat - minLat + pad * 2, minSpan), longitudeDelta: max(maxLon - minLon + pad * 2, minSpan))
        )
        let search: MKLocalSearch
        if let query = kind.query {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.region = region
            request.resultTypes = .pointOfInterest
            search = MKLocalSearch(request: request)
        } else {
            let request = MKLocalPointsOfInterestRequest(coordinateRegion: region)
            request.pointOfInterestFilter = MKPointOfInterestFilter(including: kind.categories)
            search = MKLocalSearch(request: request)
        }
        let items = try await results(of: search)
        return items.compactMap { item in
            let place = place(from: item, fallbackName: kind.title)
            guard let hit = route.locate(place.coordinate, from: progress, to: end), hit.offset <= alongRouteMaxOffset, hit.along > progress else { return nil }
            return AlongRouteResult(place: place, ahead: hit.along - progress, offset: hit.offset)
        }
        .sorted { $0.ahead < $1.ahead }
    }
}
