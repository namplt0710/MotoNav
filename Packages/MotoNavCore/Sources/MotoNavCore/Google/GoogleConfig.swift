public struct GoogleConfig: Sendable, Hashable {
    public var apiKey: String
    public var bundleIdentifier: String

    public init(apiKey: String, bundleIdentifier: String) {
        self.apiKey = apiKey
        self.bundleIdentifier = bundleIdentifier
    }
}
