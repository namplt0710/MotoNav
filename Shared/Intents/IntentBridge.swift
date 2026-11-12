import Foundation
import MotoNavCore

/// Phần app (iPhone hoặc đồng hồ) mà Siri gọi vào.
protocol MotoNavIntentHandling: AnyObject {
    var session: NavigationSession { get }
    func navigateNow(to place: Place) async throws -> RouteDTO
    func endNavigationFromIntent()
}

enum IntentBridge {
    static weak var handler: (any MotoNavIntentHandling)?

    static func require() throws -> any MotoNavIntentHandling {
        guard let handler else { throw IntentError.appNotReady }
        return handler
    }
}

enum IntentError: LocalizedError {
    case appNotReady
    case noRoute

    var errorDescription: String? {
        switch self {
        case .appNotReady: "MotoNav chưa sẵn sàng. Hãy mở app rồi thử lại."
        case .noRoute: "Không tìm được tuyến tới địa điểm này."
        }
    }
}

enum NavigationStatus {
    static func text(_ session: NavigationSession) -> String {
        guard session.isActive || session.state == .arrived, let route = session.route else {
            return "MotoNav đang không dẫn đường."
        }
        if session.state == .arrived { return "Bạn đã đến \(route.destination.name)." }
        guard let s = session.snapshot else { return "Đang chờ GPS để dẫn đường tới \(route.destination.name)." }
        var text = "Bạn sẽ đến \(route.destination.name) lúc \(NavFormatters.eta(s.eta)), còn \(NavFormatters.distance(s.remainingMeters))."
        let info = ManeuverInfo(route: route, snapshot: s)
        if !info.instruction.isEmpty {
            text += " Tiếp theo: \(info.instruction), sau \(NavFormatters.distance(info.distanceMeters))."
        }
        if let factor = session.trafficFactor, TrafficEstimate.isJam(factor) {
            text += " Đường đang kẹt."
        }
        return text
    }
}
