import MapKit
import MotoNavCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var showSettings = false
    @State private var detent: PresentationDetent = .height(220)

    private var previewRoute: NavRoute? {
        if case .preview(let dto) = model.phase { NavRoute(dto: dto) } else { nil }
    }

    var body: some View {
        NavigationStack {
            Map(position: $position) {
                UserAnnotation()
                if let route = previewRoute {
                    MapPolyline(coordinates: route.coordinates.map(\.clCoordinate))
                        .stroke(.blue, lineWidth: 6)
                    Marker(route.destination.name, systemImage: Maneuver.arrivalSymbolName, coordinate: route.destination.coordinate.clCoordinate)
                        .tint(.red)
                }
            }
            .mapControls {
                MapUserLocationButton()
                MapCompass()
            }
            .overlay(alignment: .top) {
                if !model.hasAPIKey {
                    Label("Thiếu Stadia Maps API key", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.red, in: .capsule)
                        .padding(.top, 4)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cài đặt", systemImage: "gearshape") { showSettings = true }
                }
            }
            .sheet(isPresented: .constant(true)) {
                BottomPanel(showSettings: $showSettings)
                    .presentationDetents([.height(220), .medium, .large], selection: $detent)
                    .presentationBackgroundInteraction(.enabled)
                    .interactiveDismissDisabled()
            }
            .onChange(of: model.phase) { _, phase in
                if case .preview = phase, let route = previewRoute {
                    withAnimation { position = NavCamera.overview(route) }
                    detent = .height(220)
                } else if phase == .search {
                    withAnimation { position = .userLocation(fallback: .automatic) }
                }
            }
        }
    }
}

private struct BottomPanel: View {
    @Environment(AppModel.self) private var model
    @Binding var showSettings: Bool

    var body: some View {
        @Bindable var model = model
        Group {
            switch model.phase {
            case .search:
                SearchPanel()
            case .loadingRoute(let place):
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Đang tính tuyến tới \(place.name)…")
                        .foregroundStyle(.secondary)
                    Button("Huỷ") { model.cancelPreview() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .preview(let dto):
                RoutePreviewView(route: dto)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .fullScreenCover(isPresented: $model.isNavigationPresented) {
            PhoneNavigationView()
        }
    }
}
