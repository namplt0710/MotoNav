import Foundation
import MotoNavCore
import Observation
import UIKit

@Observable
final class AppModel {
    enum Phase: Equatable {
        case search
        case loadingRoute(Place)
        case preview(RouteDTO)
    }

    let location = LocationService()
    let connectivity = ConnectivityService()
    let session: NavigationSession
    let liveActivity = LiveActivityController()
    let routesClient: RoutesClient?
    let placesClient: PlacesClient?
    @ObservationIgnored private let store = PlaceStore(url: PlaceStore.defaultURL())

    var phase: Phase = .search
    var routeError: String?
    var isNavigationPresented = false
    private(set) var favorites: [Place] = []
    private(set) var recents: [Place] = []
    private(set) var watchRoute: RouteDTO?
    private(set) var pendingRoute: RouteDTO?
    var settings: NavSettings {
        didSet {
            guard settings != oldValue else { return }
            session.settings = settings
            saveSettings()
            publishContext()
        }
    }

    @ObservationIgnored private var offRouteSince: Date?
    @ObservationIgnored private var routeChain: Set<UUID> = []
    static let watchRerouteGrace: TimeInterval = 20

    init() {
        let config = AppConfig.stadiaAPIKey.map { StadiaConfig(apiKey: $0) }
        routesClient = config.map { RoutesClient(config: $0) }
        placesClient = config.map { PlacesClient(config: $0) }
        let settings = Self.loadSettings()
        self.settings = settings
        let routes = routesClient
        session = NavigationSession(location: location, routesClient: { routes })
        session.settings = settings
        wireSession()
        wireConnectivity()
        NotificationCenter.default.addObserver(forName: UIApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.liveActivity.endAllBeforeTermination() }
        }
    }

    var hasAPIKey: Bool { routesClient != nil }

    func bootstrap() async {
        if !session.isActive { await LiveActivityController.endAll() }
        connectivity.activate()
        location.requestAuthorization()
        favorites = await store.favorites
        recents = await store.recents
        _ = try? await location.oneShotFix(maxAccuracy: 500, timeout: 10)
    }

    // MARK: Search & preview

    func choose(_ suggestion: PlaceSuggestion, search: SearchViewModel) async {
        guard let placesClient else { routeError = APIError.missingAPIKey.localizedDescription; return }
        routeError = nil
        do {
            let place = try await placesClient.place(for: suggestion)
            search.finishSession()
            await choose(place)
        } catch {
            AppLog.api.error("Place details lỗi: \(error.localizedDescription, privacy: .public)")
            routeError = error.localizedDescription
        }
    }

    func choose(_ place: Place) async {
        recents = await store.addRecent(place)
        connectivity.send(.placeUsed(place))
        await computeRoute(to: place)
    }

    func computeRoute(to place: Place) async {
        guard let routesClient else { routeError = APIError.missingAPIKey.localizedDescription; return }
        routeError = nil
        phase = .loadingRoute(place)
        do {
            let fix = try await location.oneShotFix()
            let dto = try await routesClient.computeRoute(from: fix.coordinate, heading: fix.hasValidCourse ? fix.course : nil, to: place)
            guard phase == .loadingRoute(place) else { return }
            phase = .preview(dto)
        } catch {
            AppLog.api.error("Tính tuyến lỗi: \(error.localizedDescription, privacy: .public)")
            guard phase == .loadingRoute(place) else { return }
            routeError = error.localizedDescription
            phase = .search
        }
    }

    func cancelPreview() {
        phase = .search
        routeError = nil
    }

    func isFavorite(_ place: Place) -> Bool {
        favorites.contains { $0.id == place.id }
    }

    func toggleFavorite(_ place: Place) async {
        await store.toggleFavorite(place)
        favorites = await store.favorites
        publishContext()
    }

    // MARK: Navigation

    func startNavigation(_ dto: RouteDTO) {
        routeChain = [dto.id]
        offRouteSince = nil
        watchRoute = nil
        session.start(dto)
        isNavigationPresented = true
    }

    func endNavigation() {
        let routeID = session.route?.dto.id
        let arrived = session.state == .arrived
        session.stop()
        liveActivity.end(arrived: arrived)
        if let routeID { connectivity.send(.stopNavigation(routeID: routeID)) }
        pendingRoute = nil
        routeChain = []
        publishContext()
        isNavigationPresented = false
        phase = .search
    }

    func sendTestHaptic() {
        connectivity.send(.testHaptic)
    }

    private func wireSession() {
        session.onSnapshot = { [weak self] snapshot in
            guard let self else { return }
            if !snapshot.isOffRoute { offRouteSince = nil }
            if let route = session.route {
                liveActivity.update(route: route, snapshot: snapshot, isRerouting: session.state == .rerouting)
            }
            if snapshot.hasArrived {
                liveActivity.end(arrived: true)
            }
        }
        session.onCue = { cue in
            AppLog.haptic.info("iPhone cue (không rung): \(cue.description, privacy: .public)")
        }
        session.onRouteChanged = { [weak self] dto, reason in
            guard let self else { return }
            routeChain.insert(dto.id)
            pendingRoute = dto
            publishContext()
            switch reason {
            case .started:
                connectivity.send(.startNavigation(dto))
                if let route = session.route { liveActivity.start(route: route) }
            case .rerouted:
                connectivity.send(.routeUpdated(dto))
                if let route = session.route { liveActivity.update(route: route, snapshot: nil, isRerouting: false, force: true) }
            case .remote:
                break
            }
        }
        session.deferReroute = { [weak self] in
            guard let self, connectivity.isReachable else { return false }
            let now = Date()
            if offRouteSince == nil { offRouteSince = now }
            let waiting = now.timeIntervalSince(offRouteSince!) < Self.watchRerouteGrace
            if waiting { AppLog.nav.info("Lệch tuyến, chờ Watch reroute") }
            return waiting
        }
    }

    private func wireConnectivity() {
        connectivity.onMessage = { [weak self] message in
            self?.handle(message)
        }
        connectivity.onContext = { _ in }
    }

    private func handle(_ message: SyncMessage) {
        AppLog.sync.info("iPhone nhận \(String(describing: message).prefix(60), privacy: .public)")
        switch message {
        case .startNavigation(let dto):
            if session.isActive {
                if session.adopt(dto) { routeChain.insert(dto.id) }
            } else {
                watchRoute = dto
            }
        case .routeUpdated(let dto):
            if session.isActive {
                if session.adopt(dto) {
                    routeChain.insert(dto.id)
                    offRouteSince = nil
                    pendingRoute = dto
                    publishContext()
                    if let route = session.route { liveActivity.update(route: route, snapshot: nil, isRerouting: false, force: true) }
                }
            } else if dto.isNewer(than: watchRoute) {
                watchRoute = dto
            }
        case .stopNavigation(let routeID):
            if watchRoute?.id == routeID { watchRoute = nil }
            if session.state != .idle, routeChain.contains(routeID) {
                endNavigation()
            }
        case .placeUsed(let place):
            Task {
                recents = await store.addRecent(place)
            }
        case .testHaptic:
            break
        }
    }

    // MARK: Context & settings

    func publishContext() {
        connectivity.publish(SyncContext(favorites: favorites, settings: settings, pendingRoute: pendingRoute, updatedAt: Date()))
    }

    private static let settingsKey = "navSettings"

    private static func loadSettings() -> NavSettings {
        guard let data = UserDefaults.standard.data(forKey: settingsKey),
              let settings = try? JSONDecoder().decode(NavSettings.self, from: data) else { return NavSettings() }
        return settings
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Self.settingsKey)
        }
    }

    func startWatchRoute() {
        guard let dto = watchRoute else { return }
        startNavigation(dto)
    }
}
