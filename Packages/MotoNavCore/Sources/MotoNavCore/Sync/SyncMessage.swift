import Foundation

public enum SyncMessage: Codable, Hashable, Sendable {
    case startNavigation(RouteDTO)
    case routeUpdated(RouteDTO)
    case stopNavigation(routeID: UUID)
    case testHaptic
    case placeUsed(Place)

    public func encoded() throws -> Data {
        try SyncCoding.encoder().encode(self)
    }

    public static func decode(_ data: Data) throws -> SyncMessage {
        try SyncCoding.decoder().decode(SyncMessage.self, from: data)
    }
}

public enum SyncCoding {
    private static let style = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    public static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(style.format(date))
        }
        return e
    }

    public static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = try? style.parse(s) { return date }
            if let date = try? Date.ISO8601FormatStyle().parse(s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Ngày không hợp lệ: \(s)")
        }
        return d
    }
}
