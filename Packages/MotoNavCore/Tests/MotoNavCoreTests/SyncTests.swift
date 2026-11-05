import Foundation
import Testing
@testable import MotoNavCore

struct SyncTests {
    let route = TestRoutes.lShapeDTO()

    @Test func messagesRoundTrip() throws {
        let messages: [SyncMessage] = [
            .startNavigation(route),
            .routeUpdated(route),
            .stopNavigation(routeID: route.id),
            .testHaptic,
            .placeUsed(testPlace),
        ]
        for m in messages {
            #expect(try SyncMessage.decode(m.encoded()) == m)
        }
    }

    @Test func contextRoundTrip() throws {
        let ctx = SyncContext(favorites: [testPlace], settings: NavSettings(earlyHapticDistance: 150), pendingRoute: route, updatedAt: Date(timeIntervalSince1970: 2_000))
        #expect(try SyncContext.decode(ctx.encoded()) == ctx)
        let empty = SyncContext(updatedAt: Date(timeIntervalSince1970: 0))
        #expect(try SyncContext.decode(empty.encoded()) == empty)
    }

    @Test func keepsSubSecondOrdering() throws {
        var a = route
        a.createdAt = Date(timeIntervalSince1970: 1_700_000_000.100)
        var b = route
        b.createdAt = Date(timeIntervalSince1970: 1_700_000_000.600)
        guard case .routeUpdated(let a2) = try SyncMessage.decode(SyncMessage.routeUpdated(a).encoded()),
              case .routeUpdated(let b2) = try SyncMessage.decode(SyncMessage.routeUpdated(b).encoded()) else {
            Issue.record("sai case")
            return
        }
        #expect(b2.isNewer(than: a2))
        #expect(!a2.isNewer(than: b2))
        #expect(a2.isNewer(than: nil))
    }

    @Test func datesAreISO8601() throws {
        let json = String(decoding: try SyncContext(updatedAt: Date(timeIntervalSince1970: 0)).encoded(), as: UTF8.self)
        #expect(json.contains("1970-01-01T00:00:00"))
    }
}
