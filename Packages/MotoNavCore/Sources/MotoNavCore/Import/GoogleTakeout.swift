import Foundation

public struct ImportedPlace: Hashable, Sendable {
    public var name: String
    public var address: String
    public var coordinate: Coordinate?
    public var url: String?

    public init(name: String, address: String = "", coordinate: Coordinate? = nil, url: String? = nil) {
        self.name = name
        self.address = address
        self.coordinate = coordinate
        self.url = url
    }

    public func place(at coordinate: Coordinate) -> Place {
        let key = url ?? "\(name)|\(coordinate.latitude)|\(coordinate.longitude)"
        return Place(id: "google:\(GoogleTakeout.stableHash(key))", name: name, address: address, coordinate: coordinate)
    }
}

/// Đọc file xuất từ Google Takeout ("Saved Places.json", "Saved/*.csv") và các file GeoJSON/CSV chung
/// (ví dụ list được người khác share, xuất bằng công cụ khác) có tên và toạ độ.
public enum GoogleTakeout {
    public enum ParseError: LocalizedError {
        case unsupported

        public var errorDescription: String? { "File không đúng định dạng Google Takeout." }
    }

    public static func parseSavedPlaces(_ data: Data) throws -> [ImportedPlace] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let features = root["features"] as? [[String: Any]] else { throw ParseError.unsupported }
        return features.compactMap { feature in
            let props = feature["properties"] as? [String: Any] ?? [:]
            let location = props["location"] as? [String: Any] ?? props["Location"] as? [String: Any] ?? [:]
            let url = (props["google_maps_url"] ?? props["Google Maps URL"] ?? props["url"] ?? props["URL"]) as? String
            let address = (location["address"] ?? location["Address"] ?? props["address"] ?? props["Address"]) as? String ?? ""
            let name = firstNonEmpty(
                location["name"] as? String, location["Business Name"] as? String, props["Title"] as? String,
                props["name"] as? String, props["Name"] as? String, props["title"] as? String, address
            )
            var coordinate = geometryCoordinate(feature["geometry"]) ?? legacyCoordinate(location["Geo Coordinates"])
            if coordinate == nil, let url { coordinate = self.coordinate(fromMapsURL: url) }
            guard let name else { return nil }
            return ImportedPlace(name: name, address: address, coordinate: coordinate, url: url)
        }
    }

    public static func parseListCSV(_ data: Data) throws -> [ImportedPlace] {
        guard let text = String(data: data, encoding: .utf8) else { throw ParseError.unsupported }
        let rows = parseCSV(text).filter { $0.contains { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }
        guard let header = rows.first?.map({ $0.trimmingCharacters(in: .whitespaces).lowercased() }) else { throw ParseError.unsupported }
        func column(_ names: String...) -> Int? { names.lazy.compactMap { header.firstIndex(of: $0) }.first }
        let titleCol = column("title", "name", "tên")
        let urlCol = column("url", "link", "google maps url")
        let latCol = column("latitude", "lat")
        let lonCol = column("longitude", "lng", "lon", "long")
        let addressCol = column("address", "địa chỉ")
        guard titleCol != nil, urlCol != nil || (latCol != nil && lonCol != nil) else { throw ParseError.unsupported }
        func cell(_ row: [String], _ col: Int?) -> String {
            guard let col, row.indices.contains(col) else { return "" }
            return row[col].trimmingCharacters(in: .whitespaces)
        }
        return rows.dropFirst().compactMap { row in
            let title = cell(row, titleCol)
            let url = cell(row, urlCol)
            var coordinate: Coordinate?
            if let lat = Double(cell(row, latCol)), let lon = Double(cell(row, lonCol)) { coordinate = valid(lat, lon) }
            if coordinate == nil, !url.isEmpty { coordinate = self.coordinate(fromMapsURL: url) }
            guard !title.isEmpty || coordinate != nil else { return nil }
            return ImportedPlace(name: title.isEmpty ? "Địa điểm Google" : title, address: cell(row, addressCol), coordinate: coordinate, url: url.isEmpty ? nil : url)
        }
    }

    /// Lấy toạ độ từ link Google Maps nếu link có chứa (!3d!4d, @lat,lng, /search/lat,lng, q= / ll= / query=).
    public static func coordinate(fromMapsURL url: String) -> Coordinate? {
        let decoded = url.removingPercentEncoding ?? url
        let number = #"(-?\d{1,3}\.\d+)"#
        let patterns = [
            #"!3d"# + number + #"!4d"# + number,
            "@" + number + "," + number,
            #"/search/"# + number + #",\s*\+?"# + number,
            #"[?&](?:q|ll|query|center|destination)="# + number + #",\s*\+?"# + number,
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: decoded, range: NSRange(decoded.startIndex..., in: decoded)),
                  let latRange = Range(match.range(at: 1), in: decoded),
                  let lonRange = Range(match.range(at: 2), in: decoded),
                  let lat = Double(decoded[latRange]), let lon = Double(decoded[lonRange]) else { continue }
            if let c = valid(lat, lon) { return c }
        }
        return nil
    }

    /// CSV theo RFC 4180: ngoặc kép, dấu phẩy và xuống dòng trong ô.
    public static func parseCSV(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var chars = text.makeIterator()
        var pending: Character?
        while let c = pending ?? chars.next() {
            pending = nil
            if inQuotes {
                if c == "\"" {
                    if let next = chars.next() {
                        if next == "\"" { field.append("\"") } else { inQuotes = false; pending = next }
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(c)
                }
            } else if c == "\"" {
                inQuotes = true
            } else if c == "," {
                row.append(field); field = ""
            } else if c == "\n" || c == "\r\n" || c == "\r" {
                row.append(field); field = ""
                rows.append(row); row = []
            } else if c != "\u{FEFF}" {
                field.append(c)
            }
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }

    static func stableHash(_ s: String) -> String {
        var h: UInt64 = 0xcbf29ce484222325
        for b in s.utf8 { h = (h ^ UInt64(b)) &* 0x100000001b3 }
        return String(h, radix: 16)
    }

    private static func geometryCoordinate(_ geometry: Any?) -> Coordinate? {
        guard let g = geometry as? [String: Any], let c = g["coordinates"] as? [Any], c.count >= 2,
              let lon = number(c[0]), let lat = number(c[1]) else { return nil }
        return valid(lat, lon)
    }

    private static func legacyCoordinate(_ value: Any?) -> Coordinate? {
        guard let g = value as? [String: Any], let lat = number(g["Latitude"]), let lon = number(g["Longitude"]) else { return nil }
        return valid(lat, lon)
    }

    private static func number(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s) }
        return nil
    }

    private static func valid(_ lat: Double, _ lon: Double) -> Coordinate? {
        guard (-90...90).contains(lat), (-180...180).contains(lon), !(lat == 0 && lon == 0) else { return nil }
        return Coordinate(lat, lon)
    }

    private static func firstNonEmpty(_ values: String?...) -> String? {
        values.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
    }
}
