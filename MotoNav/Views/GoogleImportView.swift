import MotoNavCore
import SwiftUI
import UniformTypeIdentifiers

struct GoogleImportView: View {
    @Environment(AppModel.self) private var model
    @State private var picking = false
    @State private var running = false
    @State private var progress = (done: 0, total: 0)
    @State private var results: [AppModel.ImportFileResult] = []

    private static let types: [UTType] = [.json, .commaSeparatedText, UTType(filenameExtension: "geojson") ?? .json]

    var body: some View {
        Form {
            Section("Cách lấy dữ liệu") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("1. Mở takeout.google.com, bấm \"Bỏ chọn tất cả\", rồi chỉ chọn **Maps (your places)** và **Saved**.")
                    Text("2. Tạo bản xuất, tải file .zip về iPhone và mở bằng app Tệp để giải nén.")
                    Text("3. Bấm \"Chọn file\" bên dưới, chọn **Saved Places.json** và/hoặc các file **.csv** trong thư mục Saved.")
                    Text("Mỗi file .csv (mỗi danh sách trên Google Maps) thành một danh mục cùng tên.")
                        .foregroundStyle(.secondary)
                }
                .font(.footnote)
                Link("Mở Google Takeout", destination: URL(string: "https://takeout.google.com/")!)
            }

            Section {
                Button {
                    picking = true
                } label: {
                    Label("Chọn file", systemImage: "doc.badge.plus")
                }
                .disabled(running)
                if running {
                    if progress.total > 0 {
                        ProgressView(value: Double(progress.done), total: Double(progress.total)) {
                            Text("Đang tìm toạ độ theo tên \(progress.done)/\(progress.total)")
                                .font(.footnote)
                        }
                    } else {
                        ProgressView("Đang nhập…")
                    }
                }
            } footer: {
                Text("Địa điểm trong file .csv thường không kèm toạ độ, MotoNav sẽ tìm lại theo tên (tối đa \(AppModel.maxGeocodeLookups) địa điểm mỗi lần, dùng credit Stadia). Kết quả tìm theo tên có thể lệch, hãy kiểm tra lại.")
            }

            if !results.isEmpty {
                Section("Kết quả") {
                    ForEach(results) { r in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.fileName).bold()
                            if let error = r.error {
                                Text(error).foregroundStyle(.red)
                            } else {
                                Text("→ \(r.categoryName): thêm \(r.added), trùng \(r.skipped)")
                                if r.foundByName > 0 { Text("Tìm theo tên: \(r.foundByName)").foregroundStyle(.secondary) }
                                if r.notFound > 0 { Text("Không tìm được toạ độ: \(r.notFound)").foregroundStyle(.orange) }
                            }
                        }
                        .font(.footnote)
                    }
                }
            }
        }
        .navigationTitle("Nhập từ Google Maps")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $picking, allowedContentTypes: Self.types, allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result, !urls.isEmpty else { return }
            running = true
            results = []
            progress = (0, 0)
            Task {
                results = await model.importGoogleTakeout(urls) { done, total in progress = (done, total) }
                running = false
            }
        }
    }
}
