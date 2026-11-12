import AppIntents
import MotoNavCore

nonisolated extension NearbyKind: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Loại địa điểm"
    static let caseDisplayRepresentations: [NearbyKind: DisplayRepresentation] = [
        .gas: DisplayRepresentation(title: "cây xăng", synonyms: ["trạm xăng", "đổ xăng"]),
        .food: DisplayRepresentation(title: "quán ăn", synonyms: ["ăn uống", "nhà hàng"]),
        .cafe: DisplayRepresentation(title: "quán cà phê", synonyms: ["cà phê", "cafe"]),
        .parking: DisplayRepresentation(title: "chỗ gửi xe", synonyms: ["gửi xe", "bãi xe"]),
        .repair: DisplayRepresentation(title: "tiệm sửa xe", synonyms: ["sửa xe", "vá xe"]),
        .atm: DisplayRepresentation(title: "ATM", synonyms: ["cây ATM", "ngân hàng"]),
        .health: DisplayRepresentation(title: "nhà thuốc", synonyms: ["bệnh viện", "y tế"]),
    ]
}

struct NearbyIntent: AppIntent {
    static let title: LocalizedStringResource = "Tìm quanh đây"
    static let description = IntentDescription("Mở MotoNav và hiện các địa điểm gần bạn.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    @Parameter(title: "Loại")
    var kind: NearbyKind

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let model = IntentBridge.handler as? AppModel else { throw IntentError.appNotReady }
        model.cancelPreview()
        await model.showNearby(kind)
        let count = model.nearbyResults.count
        if count == 0 { return .result(dialog: "Không tìm thấy \(kind.title.lowercased()) quanh đây.") }
        let first = model.nearbyResults[0]
        return .result(dialog: "Có \(count) kết quả. Gần nhất là \(first.place.name), cách \(NavFormatters.distance(first.distance)).")
    }
}
