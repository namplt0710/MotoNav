import MapKit
import MotoNavCore
import SwiftUI

struct SavedMarker: Identifiable {
    let place: Place
    let symbol: String
    let color: Color
    var id: String { "saved:\(place.id)" }
}

/// Địa điểm đã lưu hiện trên bản đồ: chỉ trong vùng đang xem và tối đa `limit` điểm gần tâm nhất, để map không chậm khi có hàng nghìn điểm.
enum SavedPlacesLayer {
    static let favoritesKey = "favorites"
    static let limit = 200
    static let compactThreshold = 25

    static func markers(model: AppModel, hidden: Set<String>, region: MKCoordinateRegion?) -> [SavedMarker] {
        guard let region else { return [] }
        var seen = Set<String>()
        var all: [SavedMarker] = []
        func add(_ places: [Place], _ symbol: String, _ color: Color) {
            for p in places where seen.insert(p.id).inserted {
                all.append(SavedMarker(place: p, symbol: symbol, color: color))
            }
        }
        if !hidden.contains(favoritesKey) { add(model.favorites, "star.fill", .yellow) }
        for c in model.categories where !hidden.contains(c.id.uuidString) {
            add(c.places, c.symbol, c.color.color)
        }
        let center = Coordinate(region.center)
        let halfLat = region.span.latitudeDelta / 2 * 1.1, halfLon = region.span.longitudeDelta / 2 * 1.1
        return all
            .filter { abs($0.place.coordinate.latitude - center.latitude) <= halfLat && abs($0.place.coordinate.longitude - center.longitude) <= halfLon }
            .sorted { GeoMath.distance($0.place.coordinate, center) < GeoMath.distance($1.place.coordinate, center) }
            .prefix(limit)
            .map { $0 }
    }

    static func decode(_ raw: String) -> Set<String> {
        Set(raw.split(separator: ",").map(String.init))
    }

    static func encode(_ set: Set<String>) -> String {
        set.sorted().joined(separator: ",")
    }
}

struct SavedLayersMenu: View {
    @Environment(AppModel.self) private var model
    @Binding var hiddenRaw: String

    var body: some View {
        let hidden = SavedPlacesLayer.decode(hiddenRaw)
        Menu("Địa điểm đã lưu", systemImage: "square.stack.3d.up") {
            Section("Hiện trên bản đồ") {
                toggle("Yêu thích", key: SavedPlacesLayer.favoritesKey, hidden: hidden)
                ForEach(model.categories) { c in
                    toggle("\(c.name) (\(c.places.count))", key: c.id.uuidString, hidden: hidden)
                }
            }
            Button("Ẩn tất cả", systemImage: "eye.slash") {
                hiddenRaw = SavedPlacesLayer.encode(Set([SavedPlacesLayer.favoritesKey] + model.categories.map(\.id.uuidString)))
            }
            Button("Hiện tất cả", systemImage: "eye") { hiddenRaw = "" }
        }
    }

    private func toggle(_ title: String, key: String, hidden: Set<String>) -> some View {
        Toggle(title, isOn: Binding(
            get: { !hidden.contains(key) },
            set: { show in
                var h = hidden
                if show { h.remove(key) } else { h.insert(key) }
                hiddenRaw = SavedPlacesLayer.encode(h)
            }
        ))
    }
}

struct SavedDot: View {
    let color: Color
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 18, height: 18)
            .background(color, in: .circle)
            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
            .contentShape(.circle.inset(by: -6))
    }
}
