import Foundation

public protocol HTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: HTTPClient {
    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await data(for: request, delegate: nil)
    }
}

struct StadiaTransport: Sendable {
    static let timeout: TimeInterval = 15
    /// Mã lỗi Valhalla nghĩa là không có đường: không gần đường nào, không có tuyến, quá xa.
    static let noRouteErrorCodes: Set<Int> = [154, 170, 171, 442, 443]

    let config: StadiaConfig
    let http: any HTTPClient

    func url(_ path: String, query: [URLQueryItem] = []) -> URL {
        var components = URLComponents(url: config.baseURL.appending(path: path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        return components.url!
    }

    func request(_ url: URL, method: String, body: Data? = nil) -> URLRequest {
        var r = URLRequest(url: url, timeoutInterval: Self.timeout)
        r.httpMethod = method
        r.setValue("Stadia-Auth \(config.apiKey)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        r.httpBody = body
        return r
    }

    func send<T: Decodable>(_ request: URLRequest, as type: T.Type) async throws -> T {
        guard !config.apiKey.isEmpty else { throw APIError.missingAPIKey }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await http.data(for: request)
        } catch let error as URLError {
            throw APIError.network(error.localizedDescription)
        }
        if let status = (response as? HTTPURLResponse)?.statusCode, !(200..<300).contains(status) {
            let parsed = Self.parseError(data)
            if let code = parsed.code, Self.noRouteErrorCodes.contains(code) { throw APIError.noRoute }
            throw APIError.http(status: status, message: parsed.message)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.decoding(String(describing: error))
        }
    }

    /// Valhalla/Stadia: {"error_code":442,"error":"..."}; geocoding: {"geocoding":{"error":"..."}}; khác: {"error":{"message"|"reason":"..."}}.
    static func parseError(_ data: Data) -> (code: Int?, message: String) {
        let fallback = String(decoding: data.prefix(200), as: UTF8.self)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return (nil, fallback) }
        let code = json["error_code"] as? Int
        if let message = json["error"] as? String { return (code, message) }
        if let error = json["error"] as? [String: Any], let message = (error["message"] ?? error["reason"]) as? String { return (code, message) }
        if let message = (json["geocoding"] as? [String: Any])?["error"] as? String { return (code, message) }
        if let message = json["message"] as? String { return (code, message) }
        return (code, fallback)
    }
}
