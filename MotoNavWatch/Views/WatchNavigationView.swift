import MapKit
import MotoNavCore
import SwiftUI

struct WatchNavigationView: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @State private var camera: MapCameraPosition = .userLocation(followsHeading: true, fallback: .automatic)
    @State private var tracker = NavCameraTracker()
    @State private var confirmEnd = false
    @State private var mapHeading: Double = 0

    private var session: NavigationSession { model.session }

    var body: some View {
        NavigationStack {
            Group {
                if session.state == .arrived {
                    WatchArrivalView(name: session.route?.destination.name ?? "") {
                        model.endNavigation()
                    }
                } else if let route = session.route {
                    TabView {
                        content(route)
                            .tag(0)
                        TripControlsView(route: route) { confirmEnd = true }
                            .tag(1)
                    }
                    .tabViewStyle(.verticalPage)
                } else {
                    ProgressView()
                }
            }
            .toolbar {
                if session.state != .arrived {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Kết thúc", systemImage: "xmark") { confirmEnd = true }
                    }
                }
            }
            .confirmationDialog("Kết thúc dẫn đường?", isPresented: $confirmEnd, titleVisibility: .visible) {
                Button("Kết thúc", role: .destructive) { model.endNavigation() }
                Button("Tiếp tục", role: .cancel) {}
            }
        }
        .onChange(of: session.snapshot) { _, snapshot in
            let arrow = NavArrow(snapshot: snapshot, fix: model.location.lastFix)
            if tracker.update(snapshot, speed: model.location.lastFix?.speed ?? 0, center: arrow?.coordinate) {
                withAnimation(.linear(duration: 0.8)) { camera = tracker.position }
            }
        }
    }

    @ViewBuilder
    private func content(_ route: NavRoute) -> some View {
        let info = ManeuverInfo(route: route, snapshot: session.snapshot)
        if isLuminanceReduced {
            VStack {
                ManeuverBanner(info: info, compact: true, large: true)
                footer
            }
        } else {
            VStack(spacing: 4) {
                ManeuverBanner(info: info, compact: true)
                    .fixedSize(horizontal: false, vertical: true)
                map(route)
                    .safeAreaPadding(.bottom, 24)
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay(alignment: .top) { statusCapsule }
                    .overlay(alignment: .topTrailing) { repeatButton }
                    .overlay(alignment: .bottom) {
                        footer
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(.black.opacity(0.6), in: .capsule)
                            .padding(.bottom, 4)
                    }
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private func map(_ route: NavRoute) -> some View {
        Map(position: $camera, interactionModes: []) {
            if let s = session.snapshot {
                let parts = route.split(atDistance: s.progressMeters)
                MapPolyline(coordinates: parts.traveled.map(\.clCoordinate))
                    .stroke(.gray.opacity(0.6), lineWidth: 5)
                MapPolyline(coordinates: parts.remaining.map(\.clCoordinate))
                    .stroke(.blue, lineWidth: 5)
            } else {
                MapPolyline(coordinates: route.coordinates.map(\.clCoordinate))
                    .stroke(.blue, lineWidth: 5)
            }
            if let arrow = NavArrow(snapshot: session.snapshot, fix: model.location.lastFix) {
                Annotation("", coordinate: arrow.coordinate.clCoordinate, anchor: .center) {
                    NavPuck(rotation: arrow.heading - mapHeading, size: 24)
                }
            } else {
                UserAnnotation()
            }
            Marker("", systemImage: Maneuver.arrivalSymbolName, coordinate: route.destination.coordinate.clCoordinate)
                .tint(.red)
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls {}
        .onMapCameraChange(frequency: .continuous) { context in
            mapHeading = context.camera.heading
        }
    }

    /// Chạm hai lần (ngón trỏ và ngón cái) để nhắc lại chỉ dẫn sắp tới.
    private var repeatButton: some View {
        Button {
            model.repeatInstruction()
        } label: {
            Image(systemName: "arrow.counterclockwise")
                .font(.caption.bold())
                .frame(width: 26, height: 26)
                .background(.black.opacity(0.6), in: .circle)
        }
        .buttonStyle(.plain)
        .handGestureShortcut(.primaryAction)
        .padding(4)
        .accessibilityLabel("Nhắc lại chỉ dẫn")
    }

    @ViewBuilder
    private var statusCapsule: some View {
        if session.state == .rerouting {
            Text("Đang tính lại…")
                .font(.caption2.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.orange, in: .capsule)
        } else if let error = session.lastError {
            Text(error)
                .font(.caption2)
                .lineLimit(2)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.red, in: .capsule)
                .onTapGesture { session.clearError() }
        } else if model.location.authorizationDenied {
            Text("Chưa có quyền vị trí")
                .font(.caption2.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.red, in: .capsule)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if let s = session.snapshot {
            Text("\(NavFormatters.eta(s.eta)) · \(NavFormatters.distance(s.remainingMeters))")
                .font(.footnote.bold())
                .monospacedDigit()
                .foregroundStyle(TrafficEstimate.isJam(session.trafficFactor) ? .orange : .primary)
        } else {
            Text("Đang chờ GPS…")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
