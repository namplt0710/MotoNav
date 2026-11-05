import Foundation

public enum APIError: Error, Equatable, Sendable, LocalizedError {
    case http(status: Int, message: String)
    case noRoute
    case decoding(String)
    case missingAPIKey
    case network(String)

    public var errorDescription: String? {
        switch self {
        case .http(let status, let message):
            switch status {
            case 401, 403: "Stadia Maps từ chối yêu cầu (\(status)). Kiểm tra API key. \(message)"
            case 429: "Đã vượt hạn mức gọi API của Stadia Maps (429)."
            default: "Lỗi máy chủ Stadia Maps (\(status)): \(message)"
            }
        case .noRoute: "Không tìm được tuyến xe máy tới điểm này."
        case .decoding: "Dữ liệu từ Stadia Maps không đọc được."
        case .missingAPIKey: "Thiếu Stadia Maps API key."
        case .network: "Không có kết nối mạng. Kiểm tra mạng rồi thử lại."
        }
    }
}
