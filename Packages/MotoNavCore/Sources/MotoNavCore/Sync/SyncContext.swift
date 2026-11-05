import Foundation

public struct SyncContext: Codable, Hashable, Sendable {
    public var favorites: [Place]
    public var settings: NavSettings
    public var pendingRoute: RouteDTO?
    public var updatedAt: Date

    public init(favorites: [Place] = [], settings: NavSettings = NavSettings(), pendingRoute: RouteDTO? = nil, updatedAt: Date = Date()) {
        self.favorites = favorites
        self.settings = settings
        self.pendingRoute = pendingRoute
        self.updatedAt = updatedAt
    }

    public func encoded() throws -> Data {
        try SyncCoding.encoder().encode(self)
    }

    public static func decode(_ data: Data) throws -> SyncContext {
        try SyncCoding.decoder().decode(SyncContext.self, from: data)
    }
}
