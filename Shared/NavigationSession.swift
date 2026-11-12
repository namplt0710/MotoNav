import Foundation
import MotoNavCore
import Observation

@Observable
final class NavigationSession {
    enum State: Equatable {
        case idle, navigating, rerouting, arrived
        case error(String)
    }

    enum RouteChangeReason {
        case started, rerouted, remote
    }

    private(set) var state: State = .idle
    private(set) var route: NavRoute?
    private(set) var snapshot: NavSnapshot?
    private(set) var lastError: String?
    var settings = NavSettings()

    var onCue: (HapticCue) -> Void = { _ in }
    var onSnapshot: (NavSnapshot) -> Void = { _ in }
    var onRouteChanged: (RouteDTO, RouteChangeReason) -> Void = { _, _ in }
    var deferReroute: () -> Bool = { false }
    /// Trả về hệ số giao thông từ vị trí hiện tại tới đích (nil = không đo được).
    var trafficProvider: ((Coordinate, Coordinate) async -> Double?)?
    private(set) var trafficFactor: Double?
    static let trafficInterval: TimeInterval = 180

    private let location: LocationService
    private let routesClient: () -> RoutesClient?
    private var engine: NavigationEngine?
    private var policy = HapticPolicy()
    private var throttle = RerouteThrottle()
    private var rerouteTask: Task<Void, Never>?
    private var trafficTask: Task<Void, Never>?
    private var lastTrafficCheck: Date?

    init(location: LocationService, routesClient: @escaping () -> RoutesClient?) {
        self.location = location
        self.routesClient = routesClient
    }

    var isActive: Bool {
        switch state {
        case .navigating, .rerouting: true
        default: false
        }
    }

    func start(_ dto: RouteDTO, trafficFactor: Double? = nil) {
        rerouteTask?.cancel()
        trafficTask?.cancel()
        trafficTask = nil
        throttle.reset()
        lastError = nil
        self.trafficFactor = trafficFactor
        lastTrafficCheck = trafficFactor == nil ? nil : Date()
        install(dto)
        state = .navigating
        location.startUpdates { [weak self] fix in self?.handle(fix) }
        AppLog.nav.info("START route=\(dto.id, privacy: .public) created=\(dto.createdAt.timeIntervalSince1970, format: .fixed(precision: 3)) dest=\(dto.destination.name, privacy: .public)")
        onRouteChanged(dto, .started)
    }

    func stop() {
        rerouteTask?.cancel()
        rerouteTask = nil
        trafficTask?.cancel()
        trafficTask = nil
        trafficFactor = nil
        lastTrafficCheck = nil
        location.stopUpdates()
        engine = nil
        route = nil
        snapshot = nil
        state = .idle
        AppLog.nav.info("STOP")
    }

    @discardableResult
    func adopt(_ dto: RouteDTO) -> Bool {
        guard dto.isNewer(than: route?.dto) else { return false }
        install(dto)
        if state == .rerouting { state = .navigating }
        AppLog.nav.info("ADOPT route=\(dto.id, privacy: .public) created=\(dto.createdAt.timeIntervalSince1970, format: .fixed(precision: 3))")
        return true
    }

    private func install(_ dto: RouteDTO) {
        let navRoute = NavRoute(dto: dto)
        route = navRoute
        var engine = NavigationEngine(route: navRoute)
        engine.durationScale = trafficFactor ?? 1
        self.engine = engine
        policy.reset()
        snapshot = nil
        AppLog.logRoute(navRoute)
    }

    private func handle(_ fix: LocationFix) {
        guard isActive, var engine else { return }
        let s = engine.update(fix)
        self.engine = engine
        snapshot = s
        onSnapshot(s)
        refreshTrafficIfNeeded(from: fix)
        if s.distanceFromRoute > 30 {
            AppLog.nav.info("FAR fix=\(fix.coordinate.latitude, format: .fixed(precision: 6)),\(fix.coordinate.longitude, format: .fixed(precision: 6)) acc=\(Int(fix.horizontalAccuracy)) course=\(Int(fix.course)) speed=\(fix.speed, format: .fixed(precision: 1)) dist=\(Int(s.distanceFromRoute)) progress=\(Int(s.progressMeters)) off=\(s.isOffRoute) route=\(self.route?.dto.id.uuidString.prefix(8) ?? "-", privacy: .public)")
        }

        for cue in policy.cues(for: s, settings: settings) {
            let step = s.nextActionableStepIndex.map(String.init) ?? "-"
            AppLog.haptic.info("HAPTIC \(cue.description, privacy: .public) step=\(step, privacy: .public) d=\(Int(s.distanceToNextActionable))")
            onCue(cue)
        }

        if s.hasArrived {
            rerouteTask?.cancel()
            state = .arrived
            location.stopUpdates()
            AppLog.nav.info("ARRIVED")
            return
        }

        if s.isOffRoute, state == .navigating, !deferReroute(), throttle.shouldReroute(now: fix.timestamp) {
            reroute(from: fix, heading: s.displayHeading)
        }
    }

    private func reroute(from fix: LocationFix, heading: Double?) {
        guard let route else { return }
        let destination = route.destination
        let stops = route.remainingStops(after: snapshot?.progressMeters ?? 0)
        guard let client = routesClient() else {
            lastError = APIError.missingAPIKey.localizedDescription
            return
        }
        state = .rerouting
        AppLog.nav.info("REROUTE từ \(fix.coordinate.latitude),\(fix.coordinate.longitude)")
        rerouteTask = Task { [weak self] in
            do {
                let dto = try await client.computeRoute(from: fix.coordinate, heading: heading, to: destination, via: stops)
                guard let self, !Task.isCancelled, self.state == .rerouting else { return }
                self.install(dto)
                self.state = .navigating
                self.lastError = nil
                AppLog.haptic.info("HAPTIC rerouted")
                self.onCue(.rerouted)
                self.onRouteChanged(dto, .rerouted)
            } catch {
                guard let self, !Task.isCancelled else { return }
                AppLog.api.error("Reroute lỗi: \(error.localizedDescription, privacy: .public)")
                self.lastError = "Không tính lại được tuyến: \(error.localizedDescription)"
                if self.state == .rerouting { self.state = .navigating }
            }
        }
    }

    private func refreshTrafficIfNeeded(from fix: LocationFix) {
        guard let trafficProvider, state == .navigating, trafficTask == nil, let destination = route?.destination.coordinate else { return }
        if let lastTrafficCheck, fix.timestamp.timeIntervalSince(lastTrafficCheck) < Self.trafficInterval { return }
        lastTrafficCheck = fix.timestamp
        let from = fix.coordinate
        trafficTask = Task { [weak self] in
            let factor = await trafficProvider(from, destination)
            guard let self, !Task.isCancelled else { return }
            self.trafficTask = nil
            guard self.isActive, let factor else { return }
            self.trafficFactor = factor
            self.engine?.durationScale = factor
        }
    }

    /// Thay tuyến đang chạy (thêm điểm dừng giữa đường); báo ra ngoài như một lần tính lại tuyến.
    func replaceRoute(_ dto: RouteDTO) {
        guard isActive else { return }
        rerouteTask?.cancel()
        install(dto)
        state = .navigating
        onRouteChanged(dto, .rerouted)
    }

    func clearError() {
        lastError = nil
    }
}
