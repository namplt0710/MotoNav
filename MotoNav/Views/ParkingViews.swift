import MotoNavCore
import SwiftUI
import UIKit

struct ParkingSection: View {
    @Environment(AppModel.self) private var model
    @State private var editing = false

    var body: some View {
        if let spot = model.parking {
            Section("Xe của bạn") {
                Button {
                    editing = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "parkingsign.circle.fill")
                            .font(.title)
                            .foregroundStyle(.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(spot.placeName.isEmpty ? "Chỗ gửi xe" : "Gửi gần \(spot.placeName)").bold()
                            Text(subtitle(spot))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        if spot.photoFileName != nil {
                            Image(systemName: "photo")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .tint(.primary)
                .swipeActions {
                    Button("Đã lấy xe", systemImage: "checkmark", role: .destructive) { model.clearParking() }
                }
            }
            .sheet(isPresented: $editing) {
                ParkingDetailView()
            }
        }
    }

    private func subtitle(_ spot: ParkingSpot) -> String {
        var parts = [spot.savedAt.formatted(.relative(presentation: .named))]
        if let me = model.location.lastFix?.coordinate {
            parts.append("cách \(NavFormatters.distance(GeoMath.distance(me, spot.coordinate)))")
        }
        if !spot.note.isEmpty { parts.append(spot.note) }
        return parts.joined(separator: " · ")
    }
}

struct ParkingDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var takingPhoto = false

    var body: some View {
        NavigationStack {
            Form {
                if let spot = model.parking {
                    Section {
                        Button {
                            ParkingService.walk(to: spot)
                        } label: {
                            Label("Chỉ đường đi bộ tới xe", systemImage: "figure.walk")
                        }
                    } footer: {
                        Text("Mở Apple Maps ở chế độ đi bộ.")
                    }
                    Section("Ghi chú") {
                        TextField("Ví dụ: tầng B2, cột 14", text: $note, axis: .vertical)
                            .onSubmit { model.updateParkingNote(note) }
                    }
                    Section("Ảnh vé xe") {
                        if spot.photoFileName != nil, let image = UIImage(contentsOfFile: ParkingService.photoURL.path) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .clipShape(.rect(cornerRadius: 8))
                        }
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button(spot.photoFileName == nil ? "Chụp vé xe" : "Chụp lại", systemImage: "camera") { takingPhoto = true }
                        }
                    }
                    Section {
                        Button("Đã lấy xe, xoá vị trí", systemImage: "checkmark.circle", role: .destructive) {
                            model.clearParking()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Chỗ gửi xe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") {
                        model.updateParkingNote(note)
                        dismiss()
                    }
                }
            }
            .onAppear { note = model.parking?.note ?? "" }
            .fullScreenCover(isPresented: $takingPhoto) {
                CameraPicker { data in
                    model.setParkingPhoto(data)
                }
                .ignoresSafeArea()
            }
        }
    }
}

/// Camera của hệ thống (SwiftUI chưa có view chụp ảnh).
struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.6) {
                parent.onImage(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
