import MapKit
import MotoNavCore
import SwiftUI

struct WatchRoutePreviewView: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let place: Place

    @State private var route: RouteDTO?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text(place.name)
                    .font(.headline)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)

                if let route {
                    let navRoute = NavRoute(dto: route)
                    Map(initialPosition: NavCamera.overview(navRoute), interactionModes: []) {
                        MapPolyline(coordinates: navRoute.coordinates.map(\.clCoordinate))
                            .stroke(.blue, lineWidth: 4)
                        Marker("", systemImage: Maneuver.arrivalSymbolName, coordinate: place.coordinate.clCoordinate)
                            .tint(.red)
                    }
                    .mapStyle(.standard(pointsOfInterest: .excludingAll))
                    .frame(height: 100)
                    .clipShape(.rect(cornerRadius: 10))

                    Text("\(NavFormatters.distance(route.distanceMeters)) · \(NavFormatters.duration(route.durationSeconds))")
                        .font(.footnote.bold())

                    Button("Bắt đầu") { model.startNavigation(route) }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)
                } else if let error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                    Button("Thử lại") { Task { await load() } }
                } else {
                    ProgressView("Đang tính tuyến…")
                        .padding(.vertical)
                }

                Button("Huỷ", role: .cancel) { dismiss() }
            }
        }
        .task { await load() }
    }

    private func load() async {
        error = nil
        route = nil
        do {
            route = try await model.computeRoute(to: place)
        } catch {
            AppLog.api.error("Watch tính tuyến lỗi: \(error.localizedDescription, privacy: .public)")
            self.error = error.localizedDescription
        }
    }
}
