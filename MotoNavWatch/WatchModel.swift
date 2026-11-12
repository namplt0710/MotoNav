import Foundation
import MotoNavCore
import Observation
import WatchKit

enum WatchScreen: Hashable {
    case search
    case preview(Place)
    case category(UUID)
}

@Observable
final class WatchModel: MotoNavIntentHandling {
    let location = LocationService()
    let connectivity = ConnectivityService()
    let session: NavigationSession
    let routesClient: RoutesClient?
    let placesClient: PlacesClient?
    @ObservationIgnored private let haptics = WatchHapticPlayer()
    @ObservationIgnored let voice = VoiceGuide()
    /// Tắt tiếng tạm thời trong chuyến đi (không đổi cài đặt trên iPhone).
    var voiceMuted = false
    var quickError: String?
    @ObservationIgnored private let store = PlaceStore(url: PlaceStore.defaultURL())

    var path: [WatchScreen] = []
    var isNavigationPresented = false
    private(set) var favorites: [Place] = []
    private(set) var categories: [PlaceCategory] = []
    private(set) var recents: [Place] = []
    private(set) var pendingRoute: RouteDTO?
    private(set) var settings = NavSettings()

    @ObservationIgnored private var routeChain: Set<UUID> = []

    init() {
        let config = AppConfig.stadiaAPIKey.map { StadiaConfig(apiKey: $0) }
        routesClient = config.map { RoutesClient(config: $0) }
        placesClient = config.map { PlacesClient(config: $0) }
        let routes = routesClient
        session = NavigationSession(location: location, routesClient: { routes })
        session.trafficProvider = { from, to in await TrafficService.factor(from: from, to: to) }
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

    func place(for suggestion: PlaceSuggestion) async throws -> Place {
        guard let placesClient else { throw APIError.missingAPIKey }
        let place = try await placesClient.place(for: suggestion)
        await use(place)
        return place
    }

    func use(_ place: Place) async {
        recents = await store.addRecent(place)
        connectivity.send(.placeUsed(place))
    }

    func computeRoute(to place: Place) async throws -> RouteDTO {
        guard let routesClient else { throw APIError.missingAPIKey }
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
        session.onCue = { [weak self] cue in
            guard let self else { return }
            haptics.play(cue)
            speak(cue)
        }
        session.onRouteChanged = { [weak self] dto, reason in
            guard let self else { return }
            routeChain.insert(dto.id)
            if reason == .rerouted {
                connectivity.send(.routeUpdated(dto))
            }
        }
    }

    // MARK: Voice & gestures

    var speaksOnWatch: Bool {
        settings.voiceEnabled && settings.voiceDevice == .watch && !voiceMuted
    }

    private func speak(_ cue: HapticCue) {
        guard speaksOnWatch, let route = session.route, let snapshot = session.snapshot,
              let text = VoicePrompts.text(for: cue, route: route, snapshot: snapshot, language: settings.voiceLanguage) else { return }
        voice.speak(text, language: settings.voiceLanguage)
    }

    /// Chạm hai lần: rung lại chỗ rẽ sắp tới và đọc lại nếu đang bật giọng nói trên đồng hồ.
    func repeatInstruction() {
        guard let route = session.route, let s = session.snapshot else { return }
        haptics.play(.now(s.nextActionableKind == .none ? .generic : s.nextActionableKind))
        guard settings.voiceEnabled, !voiceMuted else { return }
        let text = VoicePrompts.text(for: .early(s.nextActionableKind), route: route, snapshot: s, language: settings.voiceLanguage)
            ?? VoicePrompts.text(for: .early(.arrival), route: route, snapshot: s, language: settings.voiceLanguage)
        if let text { voice.speak(text, language: settings.voiceLanguage) }
    }

    // MARK: Quick launch (complication, Smart Stack)

    func open(_ url: URL) async {
        guard url.scheme == "motonav", url.host() == "go" else { return }
        let target: Place?
        switch url.lastPathComponent {
        case "home": target = settings.home
        case "work": target = settings.work
        default: return
        }
        guard let target else {
            quickError = "Chưa đặt \(url.lastPathComponent == "home" ? "Nhà" : "Công ty"). Đặt trên iPhone: Cài đặt → Nhà và công ty."
            return
        }
        do {
            _ = try await navigateNow(to: target)
        } catch {
            quickError = error.localizedDescription
        }
    }

    // MARK: Siri

    func navigateNow(to place: Place) async throws -> RouteDTO {
        if session.isActive { endNavigation() }
        await use(place)
        let dto = try await computeRoute(to: place)
        startNavigation(dto)
        return dto
    }

    func endNavigationFromIntent() {
        endNavigation()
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
        categories = context.categories
        Task {
            await store.replaceSynced(favorites: context.favorites, categories: context.categories)
            MotoNavShortcuts.updateAppShortcutParameters()
        }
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
