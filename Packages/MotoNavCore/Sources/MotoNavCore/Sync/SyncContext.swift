import Foundation

public struct SyncContext: Codable, Hashable, Sendable {
    /// updateApplicationContext giới hạn khoảng 65 KB; chừa chỗ cho tuyến đang chờ.
    public static let maxBytes = 48_000

    public var favorites: [Place]
    public var settings: NavSettings
    public var pendingRoute: RouteDTO?
    public var categories: [PlaceCategory]
    public var updatedAt: Date

    public init(favorites: [Place] = [], settings: NavSettings = NavSettings(), pendingRoute: RouteDTO? = nil, categories: [PlaceCategory] = [], updatedAt: Date = Date()) {
        self.favorites = favorites
        self.settings = settings
        self.pendingRoute = pendingRoute
        self.categories = categories
        self.updatedAt = updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        favorites = try c.decode([Place].self, forKey: .favorites)
        settings = try c.decode(NavSettings.self, forKey: .settings)
        pendingRoute = try c.decodeIfPresent(RouteDTO.self, forKey: .pendingRoute)
        categories = try c.decodeIfPresent([PlaceCategory].self, forKey: .categories) ?? []
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
    }

    public func encoded() throws -> Data {
        try SyncCoding.encoder().encode(self)
    }

    public static func decode(_ data: Data) throws -> SyncContext {
        try SyncCoding.decoder().decode(SyncContext.self, from: data)
    }

    /// Cắt bớt địa điểm trong mỗi danh mục (giữ các địa điểm đầu) cho tới khi vừa giới hạn gửi sang đồng hồ.
    public func trimmed(maxBytes: Int = SyncContext.maxBytes) -> SyncContext {
        func size(_ ctx: SyncContext) -> Int { (try? ctx.encoded().count) ?? .max }
        guard size(self) > maxBytes else { return self }
        func capped(_ cap: Int) -> SyncContext {
            var ctx = self
            ctx.categories = categories.map { var c = $0; c.places = Array(c.places.prefix(cap)); return c }
            return ctx
        }
        var lo = 0, hi = categories.map(\.places.count).max() ?? 0
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if size(capped(mid)) <= maxBytes { lo = mid } else { hi = mid - 1 }
        }
        return capped(lo)
    }
}
