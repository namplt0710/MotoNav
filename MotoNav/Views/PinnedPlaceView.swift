import MotoNavCore
import SwiftUI

struct PinnedPlaceView: View {
    @Environment(AppModel.self) private var model
    let place: Place
    @State private var saving = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(place.name)
                        .font(.title2.bold())
                    if !place.address.isEmpty {
                        Text(place.address)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if let me = model.location.lastFix?.coordinate {
                        Text("Cách bạn \(NavFormatters.distance(GeoMath.distance(me, place.coordinate)))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Menu("Đặt làm", systemImage: "ellipsis.circle") {
                    Button("Đặt làm Nhà", systemImage: "house") { model.setHome(place) }
                    Button("Đặt làm Công ty", systemImage: "briefcase") { model.setWork(place) }
                }
                .labelStyle(.iconOnly)
                .font(.title2)
                Button("Đóng", systemImage: "xmark.circle.fill") { model.cancelPreview() }
                    .labelStyle(.iconOnly)
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Button {
                    saving = true
                } label: {
                    Label("Lưu", systemImage: "bookmark")
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                Button {
                    Task { await model.choose(place) }
                } label: {
                    Label("Chỉ đường", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            Spacer(minLength: 0)
        }
        .padding()
        .sheet(isPresented: $saving) {
            SaveToCategoryView(place: place)
        }
    }
}
