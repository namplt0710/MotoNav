import Testing
@testable import MotoNavCore

struct VietnameseInstructionsTests {
    private func t(_ type: Int, _ streets: [String] = [], toward: [String] = [], exit: Int? = nil, next: [String] = [], bearing: Double? = nil) -> String {
        VietnameseInstructions.text(.init(type: type, streets: streets, toward: toward, exitCount: exit, nextStreets: next, bearing: bearing))
    }

    @Test func turns() {
        #expect(t(15, ["Lê Thánh Tôn", "Đường Lê Thánh Tôn"]) == "Rẽ trái vào Lê Thánh Tôn")
        #expect(t(10) == "Rẽ phải")
        #expect(t(9, ["A"]) == "Rẽ chếch phải vào A")
        #expect(t(16, ["A"]) == "Rẽ chếch trái vào A")
        #expect(t(13, ["Tôn Đức Thắng"]) == "Quay đầu vào Tôn Đức Thắng")
        #expect(t(14) == "Rẽ gấp trái")
    }

    @Test func departUsesCompass() {
        #expect(t(1, ["Lê Lợi"], bearing: 0) == "Đi về hướng bắc trên Lê Lợi")
        #expect(t(2, bearing: 135) == "Đi về hướng đông nam")
        #expect(t(3, ["X"], bearing: 350) == "Đi về hướng bắc trên X")
        #expect(t(1) == "Đi")
    }

    @Test func roundabout() {
        #expect(t(26, ["Ngã sáu Phù Đổng"], exit: 2, next: ["Cách Mạng Tháng Tám"]) == "Vào Ngã sáu Phù Đổng, ra ở lối thứ 2 vào Cách Mạng Tháng Tám")
        #expect(t(26) == "Vào vòng xoay")
        #expect(t(27, toward: ["Cầu Sài Gòn"]) == "Ra khỏi vòng xoay về hướng Cầu Sài Gòn")
    }

    @Test func keepAndRamps() {
        #expect(t(23, ["Nguyễn Hữu Cảnh"]) == "Giữ bên phải theo Nguyễn Hữu Cảnh")
        #expect(t(24, toward: ["Thủ Đức", "Biên Hòa", "Vũng Tàu"]) == "Giữ bên trái về hướng Thủ Đức, Biên Hòa")
        #expect(t(20, toward: ["Long Thành"]) == "Đi lối ra bên phải về hướng Long Thành")
        #expect(t(99, ["A"]) == "Đi tiếp vào A")
    }
}
