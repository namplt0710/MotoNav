import Foundation

public actor PlaceStore {
    public struct Contents: Codable, Hashable, Sendable {
        public var favorites: [Place] = []
        public var recents: [Place] = []
        public var categories: [PlaceCategory] = []

        public init() {}

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            favorites = try c.decodeIfPresent([Place].self, forKey: .favorites) ?? []
            recents = try c.decodeIfPresent([Place].self, forKey: .recents) ?? []
            categories = try c.decodeIfPresent([PlaceCategory].self, forKey: .categories) ?? []
        }
    }

    public struct ImportResult: Hashable, Sendable {
        public var categoryID: UUID
        public var added: Int
        public var skipped: Int
    }

    public static let maxRecents = 15

    private let url: URL
    private var contents: Contents

    public init(url: URL) {
        self.url = url
        if let data = try? Data(contentsOf: url), let decoded = try? JSONDecoder().decode(Contents.self, from: data) {
            contents = decoded
        } else {
            contents = Contents()
        }
    }

    public static func defaultURL() -> URL {
        URL.applicationSupportDirectory.appending(path: "places.json")
    }

    public var favorites: [Place] { contents.favorites }
    public var recents: [Place] { contents.recents }
    public var categories: [PlaceCategory] { contents.categories }
    public var snapshot: Contents { contents }

    public func isFavorite(_ id: String) -> Bool {
        contents.favorites.contains { $0.id == id }
    }

    @discardableResult
    public func addRecent(_ place: Place) -> [Place] {
        contents.recents.removeAll { $0.id == place.id }
        contents.recents.insert(place, at: 0)
        if contents.recents.count > Self.maxRecents {
            contents.recents.removeLast(contents.recents.count - Self.maxRecents)
        }
        save()
        return contents.recents
    }

    @discardableResult
    public func toggleFavorite(_ place: Place) -> Bool {
        if let i = contents.favorites.firstIndex(where: { $0.id == place.id }) {
            contents.favorites.remove(at: i)
            save()
            return false
        }
        contents.favorites.append(place)
        save()
        return true
    }

    /// Đồng hồ: lưu lại Yêu thích và danh mục nhận từ iPhone để Siri dùng khi app chưa mở.
    public func replaceSynced(favorites: [Place], categories: [PlaceCategory]) {
        guard favorites != contents.favorites || categories != contents.categories else { return }
        contents.favorites = favorites
        contents.categories = categories
        save()
    }

    // MARK: Categories

    @discardableResult
    public func createCategory(name: String, symbol: String, color: CategoryColor) -> PlaceCategory? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let category = PlaceCategory(name: trimmed, symbol: symbol, color: color)
        contents.categories.append(category)
        save()
        return category
    }

    public func updateCategory(id: UUID, name: String, symbol: String, color: CategoryColor) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let i = index(of: id) else { return }
        contents.categories[i].name = trimmed
        contents.categories[i].symbol = symbol
        contents.categories[i].color = color
        save()
    }

    public func deleteCategory(id: UUID) {
        contents.categories.removeAll { $0.id == id }
        save()
    }

    public func setPlace(_ place: Place, inCategory id: UUID, included: Bool) {
        guard let i = index(of: id) else { return }
        contents.categories[i].places.removeAll { $0.isSameLocation(as: place) }
        if included { contents.categories[i].places.insert(place, at: 0) }
        save()
    }

    public func categoryIDs(containing place: Place) -> Set<UUID> {
        Set(contents.categories.filter { $0.contains(place) }.map(\.id))
    }

    /// Gộp vào danh mục cùng tên (không phân biệt hoa thường) nếu đã có; bỏ qua địa điểm trùng.
    public func importPlaces(_ places: [Place], intoCategoryNamed name: String, symbol: String, color: CategoryColor) -> ImportResult? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let i: Int
        if let existing = contents.categories.firstIndex(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            i = existing
        } else {
            contents.categories.append(PlaceCategory(name: trimmed, symbol: symbol, color: color))
            i = contents.categories.count - 1
        }
        var added = 0, skipped = 0
        for place in places {
            if contents.categories[i].contains(place) {
                skipped += 1
            } else {
                contents.categories[i].places.append(place)
                added += 1
            }
        }
        save()
        return ImportResult(categoryID: contents.categories[i].id, added: added, skipped: skipped)
    }

    private func index(of id: UUID) -> Int? {
        contents.categories.firstIndex { $0.id == id }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(contents).write(to: url, options: .atomic)
        } catch {
            assertionFailure("PlaceStore save failed: \(error)")
        }
    }
}
