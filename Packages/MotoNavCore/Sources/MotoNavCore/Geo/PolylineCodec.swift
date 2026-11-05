public enum PolylineCodec {
    public static func decode(_ encoded: String) -> [Coordinate] {
        let bytes = Array(encoded.utf8)
        var coords: [Coordinate] = []
        var index = 0, lat = 0, lon = 0

        func next() -> Int? {
            var result = 0, shift = 0
            while index < bytes.count {
                let b = Int(bytes[index]) - 63
                index += 1
                result |= (b & 0x1F) << shift
                shift += 5
                if b < 0x20 { return (result & 1) != 0 ? ~(result >> 1) : (result >> 1) }
            }
            return nil
        }

        while index < bytes.count {
            guard let dLat = next(), let dLon = next() else { break }
            lat += dLat
            lon += dLon
            coords.append(Coordinate(latitude: Double(lat) / 1e5, longitude: Double(lon) / 1e5))
        }
        return coords
    }

    public static func encode(_ coordinates: [Coordinate]) -> String {
        var out: [UInt8] = []
        var prevLat = 0, prevLon = 0

        func append(_ value: Int) {
            var v = value < 0 ? ~(value << 1) : (value << 1)
            while v >= 0x20 {
                out.append(UInt8((0x20 | (v & 0x1F)) + 63))
                v >>= 5
            }
            out.append(UInt8(v + 63))
        }

        for c in coordinates {
            let lat = Int((c.latitude * 1e5).rounded())
            let lon = Int((c.longitude * 1e5).rounded())
            append(lat - prevLat)
            append(lon - prevLon)
            prevLat = lat
            prevLon = lon
        }
        return String(decoding: out, as: UTF8.self)
    }
}
