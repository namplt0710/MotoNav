/// Stadia không hỗ trợ `vi-VN`, nên tự dựng câu chỉ dẫn tiếng Việt từ mã maneuver + tên đường của Valhalla.
public enum VietnameseInstructions {
    public struct Input: Sendable {
        public var type: Int
        public var streets: [String]
        public var toward: [String]
        public var exitCount: Int?
        public var nextStreets: [String]
        public var bearing: Double?

        public init(type: Int, streets: [String] = [], toward: [String] = [], exitCount: Int? = nil, nextStreets: [String] = [], bearing: Double? = nil) {
            self.type = type
            self.streets = streets
            self.toward = toward
            self.exitCount = exitCount
            self.nextStreets = nextStreets
            self.bearing = bearing
        }
    }

    public static func text(_ m: Input) -> String {
        let street = m.streets.first { !$0.isEmpty }
        let next = m.nextStreets.first { !$0.isEmpty }
        let toward = m.toward.isEmpty ? nil : m.toward.prefix(2).joined(separator: ", ")
        let onto = street.map { " vào \($0)" } ?? ""
        let towardText = toward.map { " về hướng \($0)" } ?? ""

        switch m.type {
        case 1, 2, 3:
            let dir = m.bearing.map { " về hướng \(compass($0))" } ?? ""
            return "Đi\(dir)" + (street.map { " trên \($0)" } ?? "")
        case 4, 5, 6: return "Đã đến nơi"
        case 7: return street.map { "Tiếp tục trên \($0)" } ?? "Đi tiếp"
        case 8: return "Đi thẳng" + onto
        case 9: return "Rẽ chếch phải" + onto
        case 10: return "Rẽ phải" + onto
        case 11: return "Rẽ gấp phải" + onto
        case 12: return "Quay đầu bên phải" + onto
        case 13: return "Quay đầu" + onto
        case 14: return "Rẽ gấp trái" + onto
        case 15: return "Rẽ trái" + onto
        case 16: return "Rẽ chếch trái" + onto
        case 17: return "Đi thẳng lên đường dẫn" + onto + towardText
        case 18: return "Rẽ phải vào đường dẫn" + towardText
        case 19: return "Rẽ trái vào đường dẫn" + towardText
        case 20: return "Đi lối ra bên phải" + towardText
        case 21: return "Đi lối ra bên trái" + towardText
        case 22: return "Đi thẳng" + (street.map { " theo \($0)" } ?? "") + towardText
        case 23: return "Giữ bên phải" + (street.map { " theo \($0)" } ?? "") + towardText
        case 24: return "Giữ bên trái" + (street.map { " theo \($0)" } ?? "") + towardText
        case 25, 37, 38: return "Nhập làn" + onto
        case 26:
            let name = street ?? "vòng xoay"
            let exit = m.exitCount.map { ", ra ở lối thứ \($0)" } ?? ""
            return "Vào \(name)\(exit)" + (next.map { " vào \($0)" } ?? "")
        case 27: return "Ra khỏi vòng xoay" + (street.map { " vào \($0)" } ?? towardText)
        case 28: return "Lên phà" + (street.map { " \($0)" } ?? "")
        case 29: return "Rời phà" + onto
        default: return "Đi tiếp" + onto
        }
    }

    static func compass(_ bearing: Double) -> String {
        let names = ["bắc", "đông bắc", "đông", "đông nam", "nam", "tây nam", "tây", "tây bắc"]
        return names[Int((GeoMath.normalize(bearing) + 22.5) / 45) % 8]
    }
}
