import MotoNavCore
import SwiftUI

struct RoutePreviewView: View {
    @Environment(AppModel.self) private var model
    let route: RouteDTO
    @State private var saving = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(route.destination.name)
                            .font(.title2.bold())
                        if !route.destination.address.isEmpty {
                            Text(route.destination.address)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button {
                        Task { await model.toggleFavorite(route.destination) }
                    } label: {
                        Image(systemName: model.isFavorite(route.destination) ? "star.fill" : "star")
                            .font(.title2)
                            .foregroundStyle(.yellow)
                    }
                    .accessibilityLabel("Yêu thích")
                    Button {
                        saving = true
                    } label: {
                        Image(systemName: model.categories.contains { $0.contains(route.destination) } ? "bookmark.fill" : "bookmark")
                            .font(.title2)
                    }
                    .accessibilityLabel("Lưu vào danh mục")
                }

                Text(NavFormatters.routeSummary(route, trafficFactor: model.trafficFactor(for: route)))
                    .font(.headline)
                trafficLine

                ForEach(route.warnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                HStack {
                    Button("Huỷ") { model.cancelPreview() }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    Button {
                        model.startNavigation(route)
                    } label: {
                        Text("Bắt đầu").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
                .padding(.top, 6)

                Text("Tuyến xe máy · © Stadia Maps © OpenStreetMap · Giao thông ước lượng từ Apple Maps")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .sheet(isPresented: $saving) {
            SaveToCategoryView(place: route.destination)
        }
    }

    @ViewBuilder
    private var trafficLine: some View {
        if model.isCheckingTraffic {
            Label("Đang kiểm tra giao thông…", systemImage: "car.2")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            let factor = model.trafficFactor(for: route)
            Label(NavFormatters.trafficNote(baseSeconds: Double(route.durationSeconds), factor: factor), systemImage: "car.2.fill")
                .font(.subheadline)
                .foregroundStyle(TrafficEstimate.isJam(factor) ? .orange : .green)
        }
    }
}
