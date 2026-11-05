import Foundation

public protocol HTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: HTTPClient {
    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await data(for: request, delegate: nil)
    }
}

struct GoogleTransport: Sendable {
    static let timeout: TimeInterval = 15

    let config: GoogleConfig
    let http: any HTTPClient

    func request(_ url: URL, method: String, fieldMask: String? = nil, body: Data? = nil) -> URLRequest {
        var r = URLRequest(url: url, timeoutInterval: Self.timeout)
        r.httpMethod = method
        r.setValue(config.apiKey, forHTTPHeaderField: "X-Goog-Api-Key")
        r.setValue(config.bundleIdentifier, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let fieldMask { r.setValue(fieldMask, forHTTPHeaderField: "X-Goog-FieldMask") }
        r.httpBody = body
        return r
    }

    func send<T: Decodable>(_ request: URLRequest, as type: T.Type) async throws -> T {
        guard !config.apiKey.isEmpty else { throw GoogleAPIError.missingAPIKey }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await http.data(for: request)
        } catch let error as URLError {
            throw GoogleAPIError.network(error.localizedDescription)
        }
        if let status = (response as? HTTPURLResponse)?.statusCode, !(200..<300).contains(status) {
            let message = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.error.message
                ?? String(decoding: data.prefix(200), as: UTF8.self)
            throw GoogleAPIError.http(status: status, message: message)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw GoogleAPIError.decoding(String(describing: error))
        }
    }

    private struct ErrorEnvelope: Decodable {
        struct Body: Decodable { let message: String }
        let error: Body
    }
}
