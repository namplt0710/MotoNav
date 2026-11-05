import MapKit
import MotoNavCore
import SwiftUI

struct PhoneNavigationView: View {
    @Environment(AppModel.self) private var model
    @State private var camera: MapCameraPosition = .userLocation(followsHeading: true, fallback: .automatic)
    @State private var tracker = NavCameraTracker(zoom: .phone)
    @State private var confirmEnd = false

    private var session: NavigationSession { model.session }

    var body: some View {
        ZStack(alignment: .top) {
            GeometryReader { geo in
                // Đẩy tâm camera xuống ~2/3 màn hình để thấy nhiều đường phía trước.
                map
                    .safeAreaPadding(.top, geo.size.height * 0.38)
                    .safeAreaPadding(.bottom, 150)
            }
            .ignoresSafeArea()

            VStack(spacing: 8) {
                if let route = session.route {
                    ManeuverBanner(info: ManeuverInfo(route: route, snapshot: session.snapshot))
                }
                if session.state == .rerouting {
                    capsule("Đang tính lại tuyến…", systemImage: "arrow.triangle.2.circlepath", color: .orange)
                } else if session.snapshot?.isOffRoute == true {
                    capsule("Đã lệch tuyến", systemImage: "exclamationmark.triangle", color: .orange)
                }
                if let error = session.lastError {
                    capsule(error, systemImage: "wifi.exclamationmark", color: .red)
                        .onTapGesture { session.clearError() }
                }
                if model.location.authorizationDenied {
                    capsule(LocationError.denied.localizedDescription, systemImage: "location.slash", color: .red)
                }
            }
            .padding(.horizontal)

            VStack {
                Spacer()
                if session.state == .arrived {
                    arrivedPanel
                } else {
                    bottomBar
                }
            }
        }
        .onChange(of: session.snapshot) { _, snapshot in
            if tracker.update(snapshot, speed: model.location.lastFix?.speed ?? 0) {
                withAnimation(.linear(duration: 0.8)) { camera = tracker.position }
            }
        }
        .confirmationDialog("Kết thúc dẫn đường?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("Kết thúc", role: .destructive) { model.endNavigation() }
        }
    }

    private var map: some View {
        Map(position: $camera, interactionModes: []) {
            if let route = session.route {
                if let s = session.snapshot {
                    let parts = route.split(atDistance: s.progressMeters)
                    MapPolyline(coordinates: parts.traveled.map(\.clCoordinate))
                        .stroke(.gray.opacity(0.6), lineWidth: 8)
                    MapPolyline(coordinates: parts.remaining.map(\.clCoordinate))
                        .stroke(.blue, lineWidth: 8)
                } else {
                    MapPolyline(coordinates: route.coordinates.map(\.clCoordinate))
                        .stroke(.blue, lineWidth: 8)
                }
                Marker(route.destination.name, systemImage: Maneuver.arrivalSymbolName, coordinate: route.destination.coordinate.clCoordinate)
                    .tint(.red)
            }
            if let s = session.snapshot {
                Annotation("", coordinate: s.snappedCoordinate.clCoordinate) {
                    Image(systemName: "location.north.fill")
                        .font(.title)
                        .foregroundStyle(.blue)
                        .rotationEffect(.degrees(s.displayHeading - (tracker.position.camera?.heading ?? 0)))
                        .shadow(color: .white, radius: 2)
                }
            } else {
                UserAnnotation()
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls {}
    }

    private var bottomBar: some View {
        HStack {
            if let s = session.snapshot {
                VStack(alignment: .leading) {
                    Text(NavFormatters.eta(s.eta))
                        .font(.title2.bold())
                    Text("\(NavFormatters.distance(s.remainingMeters)) · \(NavFormatters.duration(s.remainingSeconds))")
                        .foregroundStyle(.secondary)
                }
            } else {
                Label("Đang chờ GPS…", systemImage: "location.magnifyingglass")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Kết thúc", role: .destructive) { confirmEnd = true }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .controlSize(.large)
        }
        .padding()
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .padding()
    }

    private var arrivedPanel: some View {
        VStack(spacing: 12) {
            Image(systemName: Maneuver.arrivalSymbolName)
                .font(.system(size: 44))
            Text("Đã đến nơi")
                .font(.title.bold())
            if let name = session.route?.destination.name {
                Text(name).foregroundStyle(.secondary)
            }
            Button {
                model.endNavigation()
            } label: {
                Text("Xong").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding()
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .padding()
    }

    private func capsule(_ text: String, systemImage: String, color: Color) -> some View {
        Label(text, systemImage: systemImage)
            .font(.subheadline.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(color, in: .capsule)
    }
}
