import AppIntents
import Foundation
import MotoNavCore

struct PlaceEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Địa điểm"
    static let defaultQuery = PlaceEntityQuery()

    let id: String
    let name: String
    let subtitle: String
    let place: Place

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(subtitle)")
    }

    /// Yêu thích, các danh mục rồi Gần đây; mỗi địa điểm một lần.
    static func all() async -> [PlaceEntity] {
        let contents = await PlaceStore(url: PlaceStore.defaultURL()).snapshot
        var seen = Set<String>()
        var result: [PlaceEntity] = []
        func add(_ place: Place, _ subtitle: String) {
            guard seen.insert(place.id).inserted else { return }
            result.append(PlaceEntity(id: place.id, name: place.name, subtitle: subtitle, place: place))
        }
        contents.favorites.forEach { add($0, "Yêu thích") }
        for category in contents.categories { category.places.forEach { add($0, category.name) } }
        contents.recents.forEach { add($0, "Gần đây") }
        return result
    }
}

struct PlaceEntityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [PlaceEntity] {
        let ids = Set(identifiers)
        return await PlaceEntity.all().filter { ids.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [PlaceEntity] {
        let query = Self.fold(string)
        guard !query.isEmpty else { return [] }
        return await PlaceEntity.all().filter { Self.fold($0.name).contains(query) || Self.fold($0.subtitle) == query }
    }

    func suggestedEntities() async throws -> [PlaceEntity] {
        Array(await PlaceEntity.all().prefix(50))
    }

    /// So khớp không phân biệt dấu và hoa thường ("pho thin" khớp "Phở Thìn").
    static func fold(_ s: String) -> String {
        s.replacingOccurrences(of: "đ", with: "d").replacingOccurrences(of: "Đ", with: "D")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
