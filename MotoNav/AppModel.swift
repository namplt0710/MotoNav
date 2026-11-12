import Foundation
import MotoNavCore
import Observation
import MapKit
import SwiftUI
import UIKit
import UserNotifications

@Observable
final class AppModel: MotoNavIntentHandling {
    enum Phase: Equatable {
        case search
        case loadingRoute(Place)
        case preview(RouteDTO)
        case pinned(Place)
    }

    struct ImportFileResult: Identifiable, Hashable {
        let id = UUID()
        let fileName: String
        var categoryName = ""
        var added = 0
        var skipped = 0
        var foundByName = 0
        var notFound = 0
        var error: String?
    }

    /// Tối đa số địa điểm thiếu toạ độ được tra lại theo tên trong một lần nhập (mỗi lần tra tốn credit Stadia).
    static let maxGeocodeLookups = 150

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
    private(set) var categories: [PlaceCategory] = []
    private(set) var nearbyKind: NearbyKind?
    private(set) var nearbyResults: [NearbyResult] = []
    private(set) var nearbyLoading = false
    private(set) var nearbyError: String?
    private(set) var previewTraffic: (routeID: UUID, factor: Double?)?
    private(set) var recents: [Place] = []
    private(set) var watchRoute: RouteDTO?
    private(set) var alternatives: [RouteDTO] = []
    private(set) var previewStops: [Place] = []
    private(set) var previewDestination: Place?
    private(set) var parking: ParkingSpot?
    @ObservationIgnored let voice = VoiceGuide()
    @ObservationIgnored private var previewOrigin: Coordinate?
    @ObservationIgnored private var parkingSavedForRoute: UUID?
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
        session.trafficProvider = { from, to in await TrafficService.factor(from: from, to: to) }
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
        categories = await store.categories
        parking = ParkingService.load()
        MotoNavShortcuts.updateAppShortcutParameters()
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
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
        previewStops = []
        await computeRoute(to: place)
    }

    func computeRoute(to place: Place) async {
        guard let routesClient else { routeError = APIError.missingAPIKey.localizedDescription; return }
        routeError = nil
        previewDestination = place
        alternatives = []
        phase = .loadingRoute(place)
        do {
            let fix = try await location.oneShotFix()
            let routes = try await routesClient.computeRoutes(from: fix.coordinate, heading: fix.hasValidCourse ? fix.course : nil, to: place, via: previewStops)
            guard phase == .loadingRoute(place) else { return }
            let dto = routes[0]
            alternatives = routes
            previewOrigin = fix.coordinate
            phase = .preview(dto)
            checkTraffic(for: dto, from: fix.coordinate)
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
        alternatives = []
        previewStops = []
        previewDestination = nil
    }

    func selectAlternative(_ dto: RouteDTO) {
        guard case .preview = phase else { return }
        phase = .preview(dto)
        if let previewOrigin { checkTraffic(for: dto, from: previewOrigin) }
    }

    func addStop(_ place: Place) async {
        guard let destination = previewDestination else { return }
        previewStops.append(place)
        await computeRoute(to: destination)
    }

    func removeStop(at index: Int) async {
        guard let destination = previewDestination, previewStops.indices.contains(index) else { return }
        previewStops.remove(at: index)
        await computeRoute(to: destination)
    }

    /// Thêm điểm dừng khi đang dẫn đường: chèn theo thứ tự sẽ đi qua rồi tính lại tuyến từ vị trí hiện tại.
    func addStopDuringNavigation(_ place: Place) async throws {
        guard let routesClient else { throw APIError.missingAPIKey }
        guard let route = session.route, session.isActive else { return }
        let progress = session.snapshot?.progressMeters ?? 0
        let distances = route.stopDistances
        var remaining: [(place: Place, along: Double)] = route.dto.stops.enumerated().compactMap { i, stop in
            let along = distances.indices.contains(i) ? distances[i] : .infinity
            return along > progress + 30 ? (stop, along) : nil
        }
        remaining.append((place, route.locate(place.coordinate, from: progress)?.along ?? .infinity))
        remaining.sort { $0.along < $1.along }
        let fix: LocationFix
        if let last = location.lastFix { fix = last } else { fix = try await location.oneShotFix() }
        let dto = try await routesClient.computeRoute(from: fix.coordinate, heading: fix.hasValidCourse ? fix.course : nil, to: route.destination, via: remaining.map(\.place))
        session.replaceRoute(dto)
    }

    func isFavorite(_ place: Place) -> Bool {
        favorites.contains { $0.id == place.id }
    }

    func toggleFavorite(_ place: Place) async {
        await store.toggleFavorite(place)
        favorites = await store.favorites
        publishContext()
        MotoNavShortcuts.updateAppShortcutParameters()
    }

    // MARK: Navigation

    func startNavigation(_ dto: RouteDTO) {
        routeChain = [dto.id]
        offRouteSince = nil
        watchRoute = nil
        alternatives = []
        previewStops = []
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.watchNotificationID])
        let factor = previewTraffic?.routeID == dto.id ? previewTraffic?.factor : nil
        session.start(dto, trafficFactor: factor)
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
            if snapshot.hasArrived { autoSaveParking() }
            if let route = session.route {
                liveActivity.update(route: route, snapshot: snapshot, isRerouting: session.state == .rerouting)
            }
            if snapshot.hasArrived {
                liveActivity.end(arrived: true)
            }
        }
        session.onCue = { [weak self] cue in
            AppLog.haptic.info("iPhone cue (không rung): \(cue.description, privacy: .public)")
            guard let self, settings.voiceEnabled, settings.voiceDevice == .phone,
                  let route = session.route, let snapshot = session.snapshot,
                  let text = VoicePrompts.text(for: cue, route: route, snapshot: snapshot, language: settings.voiceLanguage) else { return }
            voice.speak(text, language: settings.voiceLanguage)
        }
        session.onRouteChanged = { [weak self] dto, reason in
            guard let self else { return }
            routeChain.insert(dto.id)
            pendingRoute = dto
            publishContext()
            switch reason {
            case .started:
                connectivity.send(.startNavigation(dto))
                if let route = session.route {
                    liveActivity.start(route: route)
                    if settings.voiceEnabled, settings.voiceDevice == .phone {
                        voice.speak(VoicePrompts.start(route, language: settings.voiceLanguage), language: settings.voiceLanguage)
                    }
                }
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
                // Live Activity chỉ bật được khi app đang mở: mở rồi thì hiện ngay, chưa mở thì báo để người dùng chạm vào.
                if UIApplication.shared.applicationState == .active {
                    mirrorWatchRoute()
                } else {
                    notifyWatchRoute(dto)
                }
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
            if watchRoute?.id == routeID {
                watchRoute = nil
                UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.watchNotificationID])
            }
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

    // MARK: Traffic

    private func checkTraffic(for dto: RouteDTO, from origin: Coordinate) {
        previewTraffic = (dto.id, nil)
        Task {
            let factor = await TrafficService.factor(from: origin, to: dto.destination.coordinate)
            guard previewTraffic?.routeID == dto.id else { return }
            previewTraffic = (dto.id, factor)
        }
    }

    func trafficFactor(for dto: RouteDTO) -> Double? {
        previewTraffic?.routeID == dto.id ? previewTraffic?.factor : nil
    }

    var isCheckingTraffic: Bool {
        if case .preview(let dto) = phase { return previewTraffic?.routeID == dto.id && previewTraffic?.factor == nil }
        return false
    }

    // MARK: Map pin

    func pin(_ coordinate: Coordinate) async {
        guard canPin else { return }
        let place = await MapPlaces.place(at: coordinate)
        guard canPin else { return }
        phase = .pinned(place)
    }

    func pin(_ feature: MapFeature) async {
        guard canPin else { return }
        let place = await MapPlaces.place(for: feature)
        guard canPin else { return }
        phase = .pinned(place)
    }

    func pin(_ place: Place) {
        guard canPin else { return }
        phase = .pinned(place)
    }

    private var canPin: Bool {
        switch phase {
        case .search, .pinned: true
        case .loadingRoute, .preview: false
        }
    }

    // MARK: Nearby

    func showNearby(_ kind: NearbyKind) async {
        nearbyKind = kind
        nearbyResults = []
        nearbyError = nil
        nearbyLoading = true
        defer { if nearbyKind == kind { nearbyLoading = false } }
        do {
            var center = location.lastFix?.coordinate
            if center == nil { center = try? await location.oneShotFix(maxAccuracy: 500, timeout: 10).coordinate }
            guard let center else {
                nearbyError = LocationError.unavailable.localizedDescription
                return
            }
            let results = try await MapPlaces.nearby(kind, around: center)
            guard nearbyKind == kind else { return }
            nearbyResults = results
            if results.isEmpty { nearbyError = "Không tìm thấy \(kind.title.lowercased()) trong bán kính 2 km." }
        } catch {
            guard nearbyKind == kind else { return }
            AppLog.api.error("Tìm quanh đây lỗi: \(error.localizedDescription, privacy: .public)")
            nearbyError = "Không tìm được địa điểm quanh đây."
        }
    }

    func clearNearby() {
        nearbyKind = nil
        nearbyResults = []
        nearbyError = nil
        nearbyLoading = false
    }

    // MARK: Categories

    @discardableResult
    func createCategory(name: String, symbol: String, color: CategoryColor) async -> PlaceCategory? {
        let category = await store.createCategory(name: name, symbol: symbol, color: color)
        await reloadCategories()
        return category
    }

    func updateCategory(_ id: UUID, name: String, symbol: String, color: CategoryColor) async {
        await store.updateCategory(id: id, name: name, symbol: symbol, color: color)
        await reloadCategories()
    }

    func deleteCategory(_ id: UUID) async {
        await store.deleteCategory(id: id)
        await reloadCategories()
    }

    func setPlace(_ place: Place, inCategory id: UUID, included: Bool) async {
        await store.setPlace(place, inCategory: id, included: included)
        await reloadCategories()
    }

    private func reloadCategories() async {
        categories = await store.categories
        publishContext()
        MotoNavShortcuts.updateAppShortcutParameters()
    }

    // MARK: Siri

    func navigateNow(to place: Place) async throws -> RouteDTO {
        guard let routesClient else { throw APIError.missingAPIKey }
        if session.isActive { endNavigation() }
        recents = await store.addRecent(place)
        connectivity.send(.placeUsed(place))
        phase = .loadingRoute(place)
        do {
            let fix = try await location.oneShotFix()
            let dto = try await routesClient.computeRoute(from: fix.coordinate, heading: fix.hasValidCourse ? fix.course : nil, to: place)
            phase = .search
            startNavigation(dto)
            return dto
        } catch {
            phase = .search
            routeError = error.localizedDescription
            throw error
        }
    }

    func endNavigationFromIntent() {
        endNavigation()
    }

    // MARK: Google Takeout

    func importGoogleTakeout(_ urls: [URL], progress: @escaping (Int, Int) -> Void) async -> [ImportFileResult] {
        var parsed: [(url: URL, places: [ImportedPlace], result: ImportFileResult)] = []
        for url in urls {
            var result = ImportFileResult(fileName: url.lastPathComponent)
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let isCSV = url.pathExtension.lowercased() == "csv"
                let places = isCSV ? try GoogleTakeout.parseListCSV(data) : try GoogleTakeout.parseSavedPlaces(data)
                result.categoryName = isCSV ? url.deletingPathExtension().lastPathComponent : "Đã gắn sao (Google)"
                parsed.append((url, places, result))
            } catch {
                result.error = error.localizedDescription
                parsed.append((url, [], result))
            }
        }

        let missing = parsed.reduce(0) { $0 + $1.places.filter { $0.coordinate == nil }.count }
        let lookups = min(missing, Self.maxGeocodeLookups)
        var done = 0
        progress(0, lookups)

        var results: [ImportFileResult] = []
        for entry in parsed {
            var result = entry.result
            guard result.error == nil else { results.append(result); continue }
            var places: [Place] = []
            for item in entry.places {
                if let coordinate = item.coordinate {
                    places.append(item.place(at: coordinate))
                } else if done < lookups, let found = await lookup(item) {
                    done += 1
                    progress(done, lookups)
                    places.append(item.place(at: found.coordinate).with(address: found.address))
                    result.foundByName += 1
                } else {
                    if done < lookups { done += 1; progress(done, lookups) }
                    result.notFound += 1
                }
            }
            let isCSV = entry.url.pathExtension.lowercased() == "csv"
            if let summary = await store.importPlaces(places, intoCategoryNamed: result.categoryName, symbol: isCSV ? "list.bullet" : "star.fill", color: isCSV ? .blue : .yellow) {
                result.added = summary.added
                result.skipped = summary.skipped
            }
            results.append(result)
        }
        await reloadCategories()
        return results
    }

    private func lookup(_ item: ImportedPlace) async -> Place? {
        guard let placesClient else { return nil }
        let query = item.address.isEmpty ? item.name : "\(item.name), \(item.address)"
        guard let suggestion = try? await placesClient.autocomplete(query, near: nil).first else { return nil }
        return try? await placesClient.place(for: suggestion)
    }

    // MARK: Context & settings

    func publishContext() {
        let context = SyncContext(favorites: favorites, settings: settings, pendingRoute: pendingRoute, categories: categories, updatedAt: Date())
        connectivity.publish(context.trimmed())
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

    // MARK: Watch trips

    static let watchNotificationID = "watch-route"

    /// Đồng hồ đang dẫn đường: iPhone chạy cùng tuyến để có Live Activity và tắt được từ iPhone.
    func mirrorWatchRoute() {
        guard !session.isActive, let dto = watchRoute else { return }
        AppLog.nav.info("Theo tuyến từ đồng hồ \(dto.id, privacy: .public)")
        startNavigation(dto)
    }

    func appBecameActive() {
        mirrorWatchRoute()
    }

    /// Dừng chuyến đi đang chạy trên đồng hồ khi iPhone không dẫn đường.
    func stopWatchRoute() {
        guard let id = watchRoute?.id else { return }
        connectivity.send(.stopNavigation(routeID: id))
        watchRoute = nil
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.watchNotificationID])
    }

    private func notifyWatchRoute(_ dto: RouteDTO) {
        let content = UNMutableNotificationContent()
        content.title = "Đồng hồ đang dẫn đường"
        content.body = "Tới \(dto.destination.name). Chạm để hiện chỉ đường và Live Activity trên iPhone."
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.watchNotificationID, content: content, trigger: nil))
    }

    // MARK: Parking

    func saveParkingHere() async {
        var coordinate = location.lastFix?.coordinate
        if coordinate == nil { coordinate = try? await location.oneShotFix(maxAccuracy: 100, timeout: 10).coordinate }
        guard let coordinate else { routeError = LocationError.unavailable.localizedDescription; return }
        setParking(ParkingSpot(coordinate: coordinate))
    }

    private func autoSaveParking() {
        guard settings.autoSaveParking, let route = session.route, parkingSavedForRoute != route.dto.id,
              let fix = location.lastFix else { return }
        parkingSavedForRoute = route.dto.id
        setParking(ParkingSpot(coordinate: fix.coordinate, placeName: route.destination.name))
    }

    func updateParkingNote(_ note: String) {
        guard var spot = parking else { return }
        spot.note = note
        setParking(spot, keepPhoto: true)
    }

    func setParkingPhoto(_ data: Data) {
        guard var spot = parking, ParkingService.savePhoto(data) else { return }
        spot.photoFileName = ParkingService.photoName
        setParking(spot, keepPhoto: true)
    }

    func clearParking() {
        parking = nil
        ParkingService.save(nil)
    }

    private func setParking(_ spot: ParkingSpot, keepPhoto: Bool = false) {
        if !keepPhoto { try? FileManager.default.removeItem(at: ParkingService.photoURL) }
        parking = spot
        ParkingService.save(spot)
    }

    // MARK: Home & work

    func setHome(_ place: Place?) { settings.home = place }
    func setWork(_ place: Place?) { settings.work = place }
}
