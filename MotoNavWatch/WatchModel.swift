import Foundation
import MotoNavCore
import Observation
import WatchKit

enum WatchScreen: Hashable {
    case search
    case preview(Place)
    #if DEBUG
    case spike
    #endif
}

@Observable
final class WatchModel {
    let location = LocationService()
    let connectivity = ConnectivityService()
    let session: NavigationSession
    let routesClient: RoutesClient?
    let placesClient: PlacesClient?
    @ObservationIgnored private let haptics = WatchHapticPlayer()
    @ObservationIgnored private let store = PlaceStore(url: PlaceStore.defaultURL())

    var path: [WatchScreen] = []
    var isNavigationPresented = false
    private(set) var favorites: [Place] = []
    private(set) var recents: [Place] = []
    private(set) var pendingRoute: RouteDTO?
    private(set) var settings = NavSettings()

    @ObservationIgnored private var routeChain: Set<UUID> = []

    init() {
        let config = AppConfig.googleAPIKey.map { GoogleConfig(apiKey: $0, bundleIdentifier: AppConfig.bundleIdentifier) }
        routesClient = config.map { RoutesClient(config: $0) }
        placesClient = config.map { PlacesClient(config: $0) }
        let routes = routesClient
        session = NavigationSession(location: location, routesClient: { routes })
        wireSession()
        connectivity.onMessage = { [weak self] in self?.handle($0) }
        connectivity.onContext = { [weak self] in self?.apply($0) }
    }

    var hasAPIKey: Bool { routesClient != nil }

    func bootstrap() async {
        connectivity.activate()
        location.requestAuthorization()
        recents = await store.recents
    }

    // MARK: Search & route

    func details(for suggestion: PlaceSuggestion, sessionToken: String) async throws -> Place {
        guard let placesClient else { throw GoogleAPIError.missingAPIKey }
        let place = try await placesClient.details(placeId: suggestion.placeId, sessionToken: sessionToken)
        await use(place)
        return place
    }

    func use(_ place: Place) async {
        recents = await store.addRecent(place)
        connectivity.send(.placeUsed(place))
    }

    func computeRoute(to place: Place) async throws -> RouteDTO {
        guard let routesClient else { throw GoogleAPIError.missingAPIKey }
        let fix = try await location.oneShotFix()
        return try await routesClient.computeRoute(from: fix.coordinate, heading: fix.hasValidCourse ? fix.course : nil, to: place)
    }

    // MARK: Navigation

    func startNavigation(_ dto: RouteDTO, notifyPhone: Bool = true) {
        routeChain = [dto.id]
        session.start(dto)
        if notifyPhone { connectivity.send(.startNavigation(dto)) }
        path = []
        isNavigationPresented = true
    }

    func endNavigation(notifyPhone: Bool = true) {
        if notifyPhone, let id = session.route?.dto.id {
            connectivity.send(.stopNavigation(routeID: id))
        }
        session.stop()
        routeChain = []
        pendingRoute = nil
        isNavigationPresented = false
    }

    private func wireSession() {
        session.onCue = { [weak self] cue in self?.haptics.play(cue) }
        session.onRouteChanged = { [weak self] dto, reason in
            guard let self else { return }
            routeChain.insert(dto.id)
            if reason == .rerouted {
                connectivity.send(.routeUpdated(dto))
            }
        }
    }

    // MARK: Sync

    private func handle(_ message: SyncMessage) {
        AppLog.sync.info("Watch nhận \(String(describing: message).prefix(60), privacy: .public)")
        switch message {
        case .startNavigation(let dto):
            if session.isActive {
                if session.adopt(dto) { routeChain.insert(dto.id) }
            } else if WKApplication.shared().applicationState == .active {
                startNavigation(dto, notifyPhone: false)
            } else {
                pendingRoute = dto
            }
        case .routeUpdated(let dto):
            if session.isActive {
                if session.adopt(dto) {
                    routeChain.insert(dto.id)
                    haptics.play(.rerouted)
                }
            } else if dto.isNewer(than: pendingRoute) {
                pendingRoute = dto
            }
        case .stopNavigation(let routeID):
            if pendingRoute?.id == routeID { pendingRoute = nil }
            if session.state != .idle, routeChain.contains(routeID) {
                endNavigation(notifyPhone: false)
            }
        case .testHaptic:
            haptics.playTest()
        case .placeUsed(let place):
            Task { recents = await store.addRecent(place) }
        }
    }

    private func apply(_ context: SyncContext) {
        favorites = context.favorites
        settings = context.settings
        session.settings = context.settings
        if let route = context.pendingRoute {
            if session.isActive {
                if session.adopt(route) { routeChain.insert(route.id) }
            } else {
                pendingRoute = route
            }
        } else if !session.isActive {
            pendingRoute = nil
        }
    }
}
