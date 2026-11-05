import Foundation
import Testing
@testable import MotoNavCore

struct PlaceStoreTests {
    let url = FileManager.default.temporaryDirectory.appending(path: "motonav-\(UUID().uuidString)/places.json")

    private func place(_ i: Int) -> Place {
        Place(id: "p\(i)", name: "Nơi \(i)", address: "", coordinate: Coordinate(10, 106))
    }

    @Test func recentsCappedDedupedNewestFirst() async {
        let store = PlaceStore(url: url)
        for i in 0..<20 { await store.addRecent(place(i)) }
        await store.addRecent(place(10))
        let recents = await store.recents
        #expect(recents.count == 15)
        #expect(recents.first?.id == "p10")
        #expect(recents[1].id == "p19")
        #expect(Set(recents.map(\.id)).count == 15)
    }

    @Test func toggleFavorite() async {
        let store = PlaceStore(url: url)
        #expect(await store.toggleFavorite(place(1)))
        #expect(await store.isFavorite("p1"))
        #expect(await store.toggleFavorite(place(2)))
        #expect(await !store.toggleFavorite(place(1)))
        #expect(await store.favorites.map(\.id) == ["p2"])
    }

    @Test func persistsToDisk() async {
        let store = PlaceStore(url: url)
        await store.addRecent(place(1))
        await store.toggleFavorite(place(2))
        let reopened = PlaceStore(url: url)
        #expect(await reopened.recents.map(\.id) == ["p1"])
        #expect(await reopened.favorites.map(\.id) == ["p2"])
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    @Test func missingOrCorruptFileStartsEmpty() async throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        let store = PlaceStore(url: url)
        #expect(await store.recents.isEmpty)
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }
}
