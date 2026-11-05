import Foundation
import Testing
@testable import MotoNavCore

final class MockHTTP: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    private var _requests: [URLRequest] = []
    let status: Int
    let body: Data

    init(status: Int = 200, body: Data) {
        self.status = status
        self.body = body
    }

    convenience init(status: Int = 200, json: String) {
        self.init(status: status, body: Data(json.utf8))
    }

    static func fixture(_ name: String) throws -> MockHTTP {
        MockHTTP(body: try Fixture.data(name))
    }

    var requests: [URLRequest] { lock.withLock { _requests } }
    var lastRequest: URLRequest? { requests.last }
    var lastBody: String { lastRequest?.httpBody.map { String(decoding: $0, as: UTF8.self) } ?? "" }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        lock.withLock { _requests.append(request) }
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (body, response)
    }
}

enum Fixture {
    static func data(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }
}

let testConfig = StadiaConfig(apiKey: "TEST_KEY")
let testPlace = Place(id: "openstreetmap:venue:way/123", name: "Landmark 81", address: "Bình Thạnh", coordinate: Coordinate(10.7950, 106.7218))
