import Foundation

public enum GoogleAPIError: Error, Equatable, Sendable, LocalizedError {
    case http(status: Int, message: String)
    case noRoute
    case decoding(String)
    case missingAPIKey
    case network(String)

    public var errorDescription: String? {
        switch self {
        case .http(let status, let message):
            switch status {
            case 403: "Google từ chối yêu cầu (403). Kiểm tra API key và giới hạn bundle ID. \(message)"
            case 429: "Đã vượt hạn mức gọi API hôm nay (429)."
            default: "Lỗi máy chủ Google (\(status)): \(message)"
            }
        case .noRoute: "Không tìm được tuyến xe máy tới điểm này."
        case .decoding: "Dữ liệu từ Google không đọc được."
        case .missingAPIKey: "Thiếu Google API key."
        case .network: "Không có kết nối mạng. Kiểm tra mạng rồi thử lại."
        }
    }
}
