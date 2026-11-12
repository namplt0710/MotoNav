import AppIntents
import Foundation
import MotoNavCore

struct NavigateToPlaceIntent: AppIntent {
    static let title: LocalizedStringResource = "Chỉ đường tới địa điểm đã lưu"
    static let description = IntentDescription("Tính tuyến xe máy từ vị trí hiện tại và bắt đầu dẫn đường.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    @Parameter(title: "Địa điểm")
    var place: PlaceEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Chỉ đường tới \(\.$place)")
    }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let handler = try IntentBridge.require()
        let dto = try await handler.navigateNow(to: place.place)
        return .result(dialog: "Bắt đầu dẫn đường tới \(place.name), khoảng \(NavFormatters.duration(dto.durationSeconds)).")
    }
}

struct StopNavigationIntent: AppIntent {
    static let title: LocalizedStringResource = "Kết thúc dẫn đường"
    static let description = IntentDescription("Dừng phiên dẫn đường đang chạy.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let handler = try IntentBridge.require()
        guard handler.session.isActive || handler.session.state == .arrived else {
            return .result(dialog: "MotoNav đang không dẫn đường.")
        }
        handler.endNavigationFromIntent()
        return .result(dialog: "Đã kết thúc dẫn đường.")
    }
}

struct NavigationStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "Còn bao xa"
    static let description = IntentDescription("Cho biết giờ đến, quãng đường còn lại và chỗ rẽ tiếp theo.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let text = NavigationStatus.text(try IntentBridge.require().session)
        return .result(value: text, dialog: "\(text)")
    }
}
