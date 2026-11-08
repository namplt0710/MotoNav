# MotoNav

App chỉ đường **xe máy** tại Việt Nam cho iPhone và Apple Watch. Đồng hồ hiển thị bản đồ, chỉ dẫn rẽ và **rung báo trước 100 m và 25 m** tới điểm rẽ, để bạn không phải nhìn điện thoại khi lái.

Yêu cầu iOS 26+ và watchOS 26+. Giao diện tiếng Việt.

## Tính năng

- Tìm địa chỉ trong Việt Nam, xem trước tuyến, cảnh báo đoạn có cao tốc hoặc phà.
- Tuyến cho xe máy qua Stadia Maps (Valhalla), ưu tiên tránh đường cao tốc, câu chỉ dẫn tiếng Việt.
- Màn dẫn đường trên iPhone: bản đồ 3D, tô xám đoạn đã đi, kéo/zoom tự do, nút la bàn, theo hướng đi, về giữa.
- Bám tuyến chống nhảy sang chiều ngược của cùng con đường; phát hiện lệch tuyến và tự tính lại.
- Live Activity và Dynamic Island; tự tắt khi đóng app.
- Đồng bộ iPhone ↔ Apple Watch; đồng hồ cũng có thể tự tìm đường và dẫn đường.

## Cài đặt

Cần macOS với Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) và một API key của [Stadia Maps](https://stadiamaps.com/).

```bash
brew install xcodegen
```

```bash
cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
```

Điền `DEVELOPMENT_TEAM` và `STADIA_API_KEY` vào `Config/Secrets.xcconfig`. File này đã nằm trong `.gitignore`, đừng commit nó.

```bash
xcodegen generate
```

```bash
open MotoNav.xcodeproj
```

Chọn scheme `MotoNav` để chạy trên iPhone, `MotoNavWatch` để chạy trên đồng hồ. File `.xcodeproj` được sinh từ `project.yml` và không đưa vào git.

## Cấu trúc

| Thư mục | Nội dung |
| --- | --- |
| `MotoNav/` | App iPhone |
| `MotoNavWatch/` | App Apple Watch |
| `MotoNavLiveActivity/` | Widget Live Activity và Dynamic Island |
| `Shared/` | Vị trí, phiên dẫn đường, kết nối iPhone–Watch, UI dùng chung |
| `SharedActivity/` | Kiểu dữ liệu ActivityKit dùng chung |
| `Packages/MotoNavCore/` | Logic thuần: tuyến, engine dẫn đường, chính sách rung, client Stadia |
| `Tools/` | Vẽ icon/splash, chuyển polyline thành lệnh giả lập GPS |
| `Config/` | Cấu hình build và mẫu secrets |

## Kiểm thử

```bash
cd Packages/MotoNavCore && swift test
```

Test gọi API thật chỉ chạy khi có biến môi trường `STADIA_API_KEY`.

## Trạng thái

Đã chạy trên iPhone thật và mô phỏng trọn một tuyến trên Simulator. App trên Apple Watch mới chạy trên Simulator, và chưa kiểm thử thực địa khi lái xe.

## Dữ liệu bản đồ

Tuyến và địa chỉ từ [Stadia Maps](https://stadiamaps.com/) © [OpenMapTiles](https://openmaptiles.org/) © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors. Bản đồ hiển thị dùng Apple MapKit.

## Giấy phép

Mã nguồn phát hành theo [giấy phép MIT](LICENSE). Giấy phép này không bao gồm dữ liệu bản đồ và dịch vụ của Stadia Maps, OpenStreetMap và Apple; các bên đó có điều khoản riêng.
