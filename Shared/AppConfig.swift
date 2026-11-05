import Foundation

enum AppConfig {
    static var stadiaAPIKey: String? {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "StadiaAPIKey") as? String else { return nil }
        let trimmed = key.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed.hasPrefix("$(") || trimmed == "your_key_here" { return nil }
        return trimmed
    }

    static var maskedKey: String? {
        guard let key = stadiaAPIKey else { return nil }
        return "…" + key.suffix(4)
    }
}
