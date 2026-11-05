import Foundation

public actor PlaceStore {
    public struct Contents: Codable, Hashable, Sendable {
        public var favorites: [Place] = []
        public var recents: [Place] = []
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

    private func save() {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(contents).write(to: url, options: .atomic)
        } catch {
            assertionFailure("PlaceStore save failed: \(error)")
        }
    }
}
