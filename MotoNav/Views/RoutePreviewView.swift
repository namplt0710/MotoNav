import MotoNavCore
import SwiftUI

struct RoutePreviewView: View {
    @Environment(AppModel.self) private var model
    let route: RouteDTO
    @State private var saving = false
    @State private var addingStop = false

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

                if model.alternatives.count > 1 {
                    alternativesPicker
                } else {
                    Text(NavFormatters.routeSummary(route, trafficFactor: model.trafficFactor(for: route)))
                        .font(.headline)
                }
                trafficLine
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
                .padding(.vertical, 4)
                stopsSection

                ForEach(route.warnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }


                Text("Tuyến xe máy · © Stadia Maps © OpenStreetMap · Giao thông ước lượng từ Apple Maps")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .sheet(isPresented: $saving) {
            SaveToCategoryView(place: route.destination)
        }
        .sheet(isPresented: $addingStop) {
            PlacePickerView(title: "Thêm điểm dừng") { place in
                Task { await model.addStop(place) }
            }
        }
    }

    private var alternativesPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(model.alternatives.enumerated()), id: \.element.id) { i, alt in
                    let selected = alt.id == route.id
                    Button {
                        model.selectAlternative(alt)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(i == 0 ? "Đề xuất" : "Tuyến \(i + 1)")
                                .font(.caption.bold())
                            Text(NavFormatters.duration(alt.durationSeconds))
                                .font(.headline)
                            Text(NavFormatters.distance(alt.distanceMeters))
                                .font(.caption)
                                .foregroundStyle(selected ? .white.opacity(0.85) : .secondary)
                        }
                        .padding(10)
                        .frame(minWidth: 96, alignment: .leading)
                        .background(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: .rect(cornerRadius: 12))
                        .foregroundStyle(selected ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var stopsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(route.stops.enumerated()), id: \.offset) { i, stop in
                HStack {
                    Label(stop.name, systemImage: "\(i + 1).circle.fill")
                        .lineLimit(1)
                    Spacer()
                    Button("Bỏ", systemImage: "minus.circle.fill") {
                        Task { await model.removeStop(at: i) }
                    }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.red)
                }
                .font(.subheadline)
            }
            Button("Thêm điểm dừng", systemImage: "plus.circle") { addingStop = true }
                .font(.subheadline)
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
