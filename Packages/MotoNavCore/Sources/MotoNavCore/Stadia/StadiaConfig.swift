import Foundation

public struct StadiaConfig: Sendable, Hashable {
    public static let defaultBaseURL = URL(string: "https://api.stadiamaps.com")!

    public var apiKey: String
    public var baseURL: URL

    public init(apiKey: String, baseURL: URL = StadiaConfig.defaultBaseURL) {
        self.apiKey = apiKey
        self.baseURL = baseURL
    }
}
