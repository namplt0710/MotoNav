import Testing
@testable import MotoNavCore

struct PolylineCodecTests {
    @Test func decodesGoogleSample() {
        let coords = PolylineCodec.decode("_p~iF~ps|U_ulLnnqC_mqNvxq`@")
        let expected = [Coordinate(38.5, -120.2), Coordinate(40.7, -120.95), Coordinate(43.252, -126.453)]
        #expect(coords.count == 3)
        for (c, e) in zip(coords, expected) {
            #expect(abs(c.latitude - e.latitude) < 1e-5)
            #expect(abs(c.longitude - e.longitude) < 1e-5)
        }
    }

    @Test func encodesGoogleSample() {
        let encoded = PolylineCodec.encode([Coordinate(38.5, -120.2), Coordinate(40.7, -120.95), Coordinate(43.252, -126.453)])
        #expect(encoded == "_p~iF~ps|U_ulLnnqC_mqNvxq`@")
    }

    @Test func roundTrip() {
        let coords = [Coordinate(10.77251, 106.69803), Coordinate(10.7798, 106.699), Coordinate(-33.86882, 151.20929), Coordinate(0, 0)]
        let decoded = PolylineCodec.decode(PolylineCodec.encode(coords))
        #expect(decoded.count == coords.count)
        for (a, b) in zip(decoded, coords) {
            #expect(abs(a.latitude - b.latitude) < 1e-5)
            #expect(abs(a.longitude - b.longitude) < 1e-5)
        }
    }

    @Test func emptyAndGarbage() {
        #expect(PolylineCodec.decode("").isEmpty)
        #expect(PolylineCodec.encode([]).isEmpty)
        #expect(PolylineCodec.decode("_").isEmpty)
    }
}

struct PolylinePrecisionTests {
    @Test func precision6RoundTrip() {
        let coords = [Coordinate(10.772512, 106.698034), Coordinate(10.795001, 106.721799)]
        let decoded = PolylineCodec.decode(PolylineCodec.encode(coords, precision: 1e6), precision: 1e6)
        for (a, b) in zip(decoded, coords) {
            #expect(abs(a.latitude - b.latitude) < 1e-6)
            #expect(abs(a.longitude - b.longitude) < 1e-6)
        }
    }
}
