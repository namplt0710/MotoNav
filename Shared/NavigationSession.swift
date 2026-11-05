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

    private let location: LocationService
    private let routesClient: () -> RoutesClient?
    private var engine: NavigationEngine?
    private var policy = HapticPolicy()
    private var throttle = RerouteThrottle()
    private var rerouteTask: Task<Void, Never>?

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

    func start(_ dto: RouteDTO) {
        rerouteTask?.cancel()
        throttle.reset()
        lastError = nil
        install(dto)
        state = .navigating
        location.startUpdates { [weak self] fix in self?.handle(fix) }
        AppLog.nav.info("START route=\(dto.id, privacy: .public) created=\(dto.createdAt.timeIntervalSince1970, format: .fixed(precision: 3)) dest=\(dto.destination.name, privacy: .public)")
        onRouteChanged(dto, .started)
    }

    func stop() {
        rerouteTask?.cancel()
        rerouteTask = nil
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
        engine = NavigationEngine(route: navRoute)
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
        guard let destination = route?.destination else { return }
        guard let client = routesClient() else {
            lastError = APIError.missingAPIKey.localizedDescription
            return
        }
        state = .rerouting
        AppLog.nav.info("REROUTE từ \(fix.coordinate.latitude),\(fix.coordinate.longitude)")
        rerouteTask = Task { [weak self] in
            do {
                let dto = try await client.computeRoute(from: fix.coordinate, heading: heading, to: destination)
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

    func clearError() {
        lastError = nil
    }
}
