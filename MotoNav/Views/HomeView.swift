import MapKit
import MotoNavCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var showSettings = false
    @State private var detent: PresentationDetent = .height(220)
    @State private var selection: MapSelection<String>?
    @State private var visibleRegion: MKCoordinateRegion?
    @AppStorage("hiddenSavedLayers") private var hiddenLayersRaw = ""
    @State private var oldPhaseWasPreview = false

    private var savedMarkers: [SavedMarker] {
        SavedPlacesLayer.markers(model: model, hidden: SavedPlacesLayer.decode(hiddenLayersRaw), region: visibleRegion)
    }

    private var isPinned: Bool {
        if case .pinned = model.phase { true } else { false }
    }

    private var previewRoute: NavRoute? {
        if case .preview(let dto) = model.phase { NavRoute(dto: dto) } else { nil }
    }

    var body: some View {
        NavigationStack {
            MapReader { proxy in
                Map(position: $position, selection: $selection) {
                    UserAnnotation()
                    if let spot = model.parking {
                        Marker("Xe của bạn", systemImage: "parkingsign", coordinate: spot.coordinate.clCoordinate)
                            .tint(.blue)
                    }
                    if model.phase == .search || isPinned {
                        let markers = savedMarkers
                        // Nhiều điểm thì vẽ chấm nhỏ để không che bản đồ; ít điểm thì dùng ghim có tên.
                        if markers.count > SavedPlacesLayer.compactThreshold {
                            ForEach(markers) { m in
                                Annotation(m.place.name, coordinate: m.place.coordinate.clCoordinate, anchor: .center) {
                                    SavedDot(color: m.color, symbol: m.symbol)
                                }
                                .annotationTitles(.hidden)
                                .tag(MapSelection(m.id))
                            }
                        } else {
                            ForEach(markers) { m in
                                Marker(m.place.name, systemImage: m.symbol, coordinate: m.place.coordinate.clCoordinate)
                                    .tint(m.color)
                                    .tag(MapSelection(m.id))
                            }
                        }
                    }
                    if let route = previewRoute {
                        ForEach(model.alternatives.filter { $0.id != route.dto.id }) { alt in
                            MapPolyline(coordinates: NavRoute(dto: alt).coordinates.map(\.clCoordinate))
                                .stroke(.gray.opacity(0.7), lineWidth: 5)
                        }
                        MapPolyline(coordinates: route.coordinates.map(\.clCoordinate))
                            .stroke(.blue, lineWidth: 6)
                        ForEach(Array(route.dto.stops.enumerated()), id: \.offset) { i, stop in
                            Marker(stop.name, systemImage: "\(i + 1).circle", coordinate: stop.coordinate.clCoordinate)
                                .tint(.purple)
                        }
                        Marker(route.destination.name, systemImage: Maneuver.arrivalSymbolName, coordinate: route.destination.coordinate.clCoordinate)
                            .tint(.red)
                    }
                    if case .pinned(let place) = model.phase {
                        Marker(place.name, systemImage: "mappin", coordinate: place.coordinate.clCoordinate)
                            .tint(.red)
                    }
                    if model.phase == .search, let kind = model.nearbyKind {
                        ForEach(model.nearbyResults) { result in
                            Marker(result.place.name, systemImage: kind.symbol, coordinate: result.place.coordinate.clCoordinate)
                                .tint(.orange)
                        }
                    }
                }
                .mapStyle(.standard(pointsOfInterest: .all, showsTraffic: true))
                .onMapCameraChange(frequency: .onEnd) { context in
                    visibleRegion = context.region
                }
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.5)
                        .sequenced(before: DragGesture(minimumDistance: 0))
                        .onEnded { value in
                            guard case .second(true, let drag?) = value,
                                  let coordinate = proxy.convert(drag.location, from: .local) else { return }
                            Task { await model.pin(Coordinate(coordinate)) }
                        }
                )
            }
            .onChange(of: selection) { _, selected in
                guard let selected else { return }
                selection = nil
                if let feature = selected.feature {
                    Task { await model.pin(feature) }
                } else if let id = selected.value, let marker = savedMarkers.first(where: { $0.id == id }) {
                    model.pin(marker.place)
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
                ToolbarItem(placement: .topBarLeading) {
                    SavedLayersMenu(hiddenRaw: $hiddenLayersRaw)
                }
            }
            .sheet(isPresented: .constant(true)) {
                BottomPanel(showSettings: $showSettings)
                    .presentationDetents([.height(220), .height(320), .medium, .large], selection: $detent)
                    .presentationBackgroundInteraction(.enabled)
                    .interactiveDismissDisabled()
            }
            .onChange(of: model.phase) { _, phase in
                if case .preview = phase, let route = previewRoute {
                    withAnimation { position = NavCamera.overview(route) }
                    detent = .height(320)
                } else if case .pinned = phase {
                    detent = .height(220)
                } else if phase == .search, oldPhaseWasPreview {
                    withAnimation { position = .userLocation(fallback: .automatic) }
                }
                oldPhaseWasPreview = { if case .preview = phase { return true } else { return false } }()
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
            case .pinned(let place):
                PinnedPlaceView(place: place)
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
