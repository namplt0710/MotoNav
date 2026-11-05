import Foundation

enum AppConfig {
    static let bundleIdentifier = "com.namplt.motonav"

    static var googleAPIKey: String? {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "GoogleAPIKey") as? String else { return nil }
        let trimmed = key.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed.hasPrefix("$(") || trimmed == "your_key_here" { return nil }
        return trimmed
    }

    static var maskedKey: String? {
        guard let key = googleAPIKey else { return nil }
        return "…" + key.suffix(4)
    }
}
