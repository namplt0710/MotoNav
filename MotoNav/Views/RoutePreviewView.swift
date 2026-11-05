import MotoNavCore
import SwiftUI

struct RoutePreviewView: View {
    @Environment(AppModel.self) private var model
    let route: RouteDTO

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
                }

                Text(NavFormatters.routeSummary(route))
                    .font(.headline)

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

                Text("Tuyến xe máy · © Stadia Maps © OpenStreetMap")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}
