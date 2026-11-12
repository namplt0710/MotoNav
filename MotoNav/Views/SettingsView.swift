import MotoNavCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var testSent = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section("Rung") {
                    Stepper(value: $model.settings.earlyHapticDistance, in: NavSettings.earlyRange, step: 25) {
                        Text("Rung trước khi rẽ: \(model.settings.earlyHapticDistance) m")
                    }
                    Button(testSent ? "Đã gửi lệnh rung" : "Thử rung trên đồng hồ") {
                        model.sendTestHaptic()
                        testSent = true
                    }
                    .disabled(!model.connectivity.isPaired)
                }

                Section("Apple Watch") {
                    status("Đã ghép đôi", model.connectivity.isPaired)
                    status("Đã cài MotoNav", model.connectivity.isWatchAppInstalled)
                    status("Đang kết nối", model.connectivity.isReachable)
                }

                Section("Địa điểm") {
                    NavigationLink {
                        GoogleImportView()
                    } label: {
                        Label("Nhập từ Google Maps", systemImage: "square.and.arrow.down")
                    }
                }

                Section("Stadia Maps") {
                    if let masked = AppConfig.maskedKey {
                        LabeledContent("API key", value: "Đã cấu hình (\(masked))")
                    } else {
                        LabeledContent("API key") {
                            Text("Thiếu key").foregroundStyle(.red)
                        }
                        Text("Điền STADIA_API_KEY trong Config/Secrets.xcconfig rồi chạy lại xcodegen generate.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Link("Dữ liệu tuyến đường và tìm kiếm: © Stadia Maps © OpenStreetMap", destination: URL(string: "https://stadiamaps.com/attribution/")!)
                        .font(.footnote)
                }

                Section("Vị trí") {
                    if model.location.authorizationDenied {
                        Text(LocationError.denied.localizedDescription)
                            .foregroundStyle(.red)
                    } else {
                        Text("Đã cho phép").foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
        }
    }

    private func status(_ title: String, _ ok: Bool) -> some View {
        LabeledContent(title) {
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(ok ? .green : .secondary)
        }
    }
}
