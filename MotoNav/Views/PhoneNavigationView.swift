import MapKit
import MotoNavCore
import SwiftUI

struct PhoneNavigationView: View {
    @Environment(AppModel.self) private var model
    @State private var camera: MapCameraPosition = .userLocation(followsHeading: true, fallback: .automatic)
    @State private var tracker = NavCameraTracker(zoom: .phone)
    @State private var following = true
    @State private var mapHeading: Double = 0
    @State private var confirmEnd = false
    @State private var searchingAlongRoute = false

    private var session: NavigationSession { model.session }
    private var arrow: NavArrow? { NavArrow(snapshot: session.snapshot, fix: model.location.lastFix) }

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

            VStack(spacing: 12) {
                Spacer()
                if session.state != .arrived {
                    mapButtons
                }
                if session.state == .arrived {
                    arrivedPanel
                } else {
                    bottomBar
                }
            }
        }
        .onChange(of: session.snapshot) { _, snapshot in
            updateCamera(snapshot)
        }
        .onChange(of: camera.positionedByUser) { _, byUser in
            if byUser { following = false }
        }
        .sheet(isPresented: $searchingAlongRoute) {
            AlongRouteView()
        }
        .confirmationDialog("Kết thúc dẫn đường?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("Kết thúc", role: .destructive) { model.endNavigation() }
        }
    }

    private var map: some View {
        Map(position: $camera, interactionModes: .all) {
            if let route = session.route {
                if let s = session.snapshot {
                    let parts = route.split(atDistance: s.progressMeters)
                    MapPolyline(coordinates: parts.traveled.map(\.clCoordinate))
                        .stroke(Color(white: 0.55).opacity(0.7), style: Self.routeStyle(9))
                    MapPolyline(coordinates: parts.remaining.map(\.clCoordinate))
                        .stroke(Self.routeOutline, style: Self.routeStyle(13))
                    MapPolyline(coordinates: parts.remaining.map(\.clCoordinate))
                        .stroke(Self.routeFill, style: Self.routeStyle(9))
                } else {
                    MapPolyline(coordinates: route.coordinates.map(\.clCoordinate))
                        .stroke(Self.routeOutline, style: Self.routeStyle(13))
                    MapPolyline(coordinates: route.coordinates.map(\.clCoordinate))
                        .stroke(Self.routeFill, style: Self.routeStyle(9))
                }
                Marker(route.destination.name, systemImage: Maneuver.arrivalSymbolName, coordinate: route.destination.coordinate.clCoordinate)
                    .tint(.red)
                ForEach(Array(route.dto.stops.enumerated()), id: \.offset) { i, stop in
                    Marker(stop.name, systemImage: "\(i + 1).circle", coordinate: stop.coordinate.clCoordinate)
                        .tint(.purple)
                }
            }
            if let arrow {
                Annotation("", coordinate: arrow.coordinate.clCoordinate) {
                    NavArrowView(rotation: arrow.heading - mapHeading)
                }
            } else {
                UserAnnotation()
            }
        }
        .mapStyle(.standard(
            elevation: .realistic,
            pointsOfInterest: .including([.gasStation, .parking, .hospital, .police, .pharmacy, .atm, .cafe, .restaurant, .store]),
            showsTraffic: true
        ))
        .mapControls {}
        .onMapCameraChange(frequency: .continuous) { context in
            mapHeading = context.camera.heading
        }
    }

    private static let routeFill = Color(red: 0.16, green: 0.52, blue: 1.0)
    private static let routeOutline = Color(red: 0.05, green: 0.27, blue: 0.70)

    private static func routeStyle(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
    }

    private var mapButtons: some View {
        ZStack(alignment: .bottom) {
            // Đặt giữa để không che logo/Legal của Apple Maps ở góc trái.
            if !following {
                Button {
                    follow(headingUp: tracker.headingUp)
                } label: {
                    Label("Về giữa", systemImage: "location.fill")
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(.regularMaterial, in: .capsule)
                }
                .tint(.primary)
            }
            VStack(spacing: 12) {
                Button {
                    model.settings.voiceEnabled.toggle()
                    if !model.settings.voiceEnabled { model.voice.stop() }
                } label: {
                    Image(systemName: model.settings.voiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.title3.weight(.semibold))
                        .frame(width: 52, height: 52)
                        .background(.regularMaterial, in: .circle)
                }
                .tint(.primary)
                .accessibilityLabel(model.settings.voiceEnabled ? "Tắt giọng nói" : "Bật giọng nói")

                Button {
                    searchingAlongRoute = true
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.title3.weight(.semibold))
                        .frame(width: 52, height: 52)
                        .background(.regularMaterial, in: .circle)
                }
                .tint(.primary)
                .accessibilityLabel("Tìm trên đường")

                Button {
                    follow(headingUp: false)
                } label: {
                    CompassIcon(mapHeading: mapHeading, active: following && !tracker.headingUp)
                }
                .accessibilityLabel("La bàn: hướng Bắc lên trên")

                Button {
                    follow(headingUp: true)
                } label: {
                    Image(systemName: following && tracker.headingUp ? "location.north.line.fill" : "location.north.line")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(following && tracker.headingUp ? .white : .blue)
                        .frame(width: 52, height: 52)
                        .background(following && tracker.headingUp ? AnyShapeStyle(.blue) : AnyShapeStyle(.regularMaterial), in: .circle)
                }
                .accessibilityLabel("Bản đồ xoay theo hướng đi")
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal)
    }

    private func follow(headingUp: Bool) {
        tracker.headingUp = headingUp
        tracker.reset()
        following = true
        updateCamera(session.snapshot)
    }

    private func updateCamera(_ snapshot: NavSnapshot?) {
        guard following else { return }
        if tracker.update(snapshot, speed: model.location.lastFix?.speed ?? 0, center: arrow?.coordinate) {
            withAnimation(.linear(duration: 0.8)) { camera = tracker.position }
        }
    }

    private var bottomBar: some View {
        HStack {
            if let s = session.snapshot {
                VStack(alignment: .leading) {
                    Text(NavFormatters.eta(s.eta))
                        .font(.title2.bold())
                    Text("\(NavFormatters.distance(s.remainingMeters)) · \(NavFormatters.duration(s.remainingSeconds))")
                        .foregroundStyle(.secondary)
                    if let factor = session.trafficFactor, TrafficEstimate.isJam(factor) {
                        Label("Kẹt xe +\(NavFormatters.duration(s.remainingSeconds * (1 - 1 / factor)))", systemImage: "car.2.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                    }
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
        .padding([.horizontal, .bottom])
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

private struct CompassIcon: View {
    let mapHeading: Double
    let active: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(active ? AnyShapeStyle(.blue) : AnyShapeStyle(.regularMaterial))
            VStack(spacing: 0) {
                Image(systemName: "arrowtriangle.up.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.red)
                Text("B")
                    .font(.caption.bold())
                    .foregroundStyle(active ? .white : .primary)
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(active ? .white.opacity(0.7) : .secondary)
            }
            .rotationEffect(.degrees(-mapHeading))
        }
        .frame(width: 52, height: 52)
    }
}

struct NavArrowView: View {
    let rotation: Double

    var body: some View {
        Image(systemName: "location.north.fill")
            .font(.title)
            .foregroundStyle(.blue)
            .rotationEffect(.degrees(rotation))
            .shadow(color: .white, radius: 2)
    }
}
