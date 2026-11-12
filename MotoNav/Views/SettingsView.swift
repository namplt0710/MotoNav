import MotoNavCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var testSent = false
    @State private var pickingHome = false
    @State private var pickingWork = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    Toggle("Đọc chỉ dẫn bằng giọng nói", isOn: $model.settings.voiceEnabled)
                    Picker("Ngôn ngữ", selection: $model.settings.voiceLanguage) {
                        Text("Tiếng Việt").tag(VoiceLanguage.vietnamese)
                        Text("English").tag(VoiceLanguage.english)
                    }
                    .disabled(!model.settings.voiceEnabled)
                    Picker("Đọc trên", selection: $model.settings.voiceDevice) {
                        Text("iPhone").tag(VoiceDevice.phone)
                        Text("Apple Watch").tag(VoiceDevice.watch)
                    }
                    .disabled(!model.settings.voiceEnabled)
                    Button("Nghe thử", systemImage: "speaker.wave.2") {
                        let text = model.settings.voiceLanguage == .english ? "In 100 meters, turn left." : "100 mét nữa, rẽ trái."
                        model.voice.speak(text, language: model.settings.voiceLanguage)
                    }
                } header: {
                    Text("Giọng nói")
                } footer: {
                    Text("Nghe rõ nhất qua tai nghe. Có thể bật/tắt nhanh bằng nút loa trên màn hình dẫn đường.")
                }

                Section("Nhà và công ty") {
                    quickPlace("Nhà", "house.fill", model.settings.home, pick: { pickingHome = true }, clear: { model.setHome(nil) })
                    quickPlace("Công ty", "briefcase.fill", model.settings.work, pick: { pickingWork = true }, clear: { model.setWork(nil) })
                }

                Section {
                    Toggle("Tự lưu chỗ gửi xe khi tới nơi", isOn: $model.settings.autoSaveParking)
                } header: {
                    Text("Gửi xe")
                }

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
            .sheet(isPresented: $pickingHome) {
                PlacePickerView(title: "Chọn Nhà") { model.setHome($0) }
            }
            .sheet(isPresented: $pickingWork) {
                PlacePickerView(title: "Chọn Công ty") { model.setWork($0) }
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

    private func quickPlace(_ title: String, _ icon: String, _ place: Place?, pick: @escaping () -> Void, clear: @escaping () -> Void) -> some View {
        Button(action: pick) {
            LabeledContent {
                Text(place?.name ?? "Chưa đặt").lineLimit(1)
            } label: {
                Label(title, systemImage: icon)
            }
        }
        .tint(.primary)
        .swipeActions {
            if place != nil { Button("Bỏ", role: .destructive, action: clear) }
        }
    }

    private func status(_ title: String, _ ok: Bool) -> some View {
        LabeledContent(title) {
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(ok ? .green : .secondary)
        }
    }
}
