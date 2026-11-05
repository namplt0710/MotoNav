import CoreLocation
import Foundation
import MotoNavCore
import Observation

enum LocationError: LocalizedError {
    case denied
    case timeout
    case unavailable

    var errorDescription: String? {
        switch self {
        case .denied: "MotoNav chưa được phép dùng vị trí. Vào Cài đặt > Quyền riêng tư > Dịch vụ định vị để bật."
        case .timeout: "Không lấy được vị trí GPS. Hãy ra chỗ thoáng rồi thử lại."
        case .unavailable: "Không lấy được vị trí."
        }
    }
}

@Observable
final class LocationService {
    private(set) var lastFix: LocationFix?
    private(set) var authorizationDenied = false
    private(set) var isUpdating = false

    private var serviceSession: CLServiceSession?
    private var diagnosticsTask: Task<Void, Never>?
    private var backgroundSession: CLBackgroundActivitySession?
    private var updatesTask: Task<Void, Never>?

    func requestAuthorization() {
        guard serviceSession == nil else { return }
        let session = CLServiceSession(authorization: .whenInUse)
        serviceSession = session
        diagnosticsTask = Task { [weak self] in
            do {
                for try await diagnostic in session.diagnostics {
                    self?.authorizationDenied = diagnostic.authorizationDenied || diagnostic.authorizationDeniedGlobally
                }
            } catch {}
        }
    }

    func startUpdates(onFix: @escaping (LocationFix) -> Void) {
        stopUpdates()
        requestAuthorization()
        backgroundSession = CLBackgroundActivitySession()
        isUpdating = true
        updatesTask = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.otherNavigation) {
                    guard let self, !Task.isCancelled else { return }
                    if update.authorizationDenied || update.authorizationDeniedGlobally {
                        authorizationDenied = true
                    }
                    guard let location = update.location else { continue }
                    authorizationDenied = false
                    let fix = LocationFix(location)
                    lastFix = fix
                    onFix(fix)
                }
            } catch {
                AppLog.nav.error("liveUpdates lỗi: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func stopUpdates() {
        updatesTask?.cancel()
        updatesTask = nil
        backgroundSession?.invalidate()
        backgroundSession = nil
        isUpdating = false
    }

    func oneShotFix(maxAccuracy: Double = 100, timeout: TimeInterval = 15) async throws -> LocationFix {
        requestAuthorization()
        if let lastFix, lastFix.horizontalAccuracy <= maxAccuracy, Date().timeIntervalSince(lastFix.timestamp) < 10 {
            return lastFix
        }
        let fix = try await withThrowingTaskGroup(of: LocationFix.self) { group in
            group.addTask {
                for try await update in CLLocationUpdate.liveUpdates(.otherNavigation) {
                    if update.authorizationDenied || update.authorizationDeniedGlobally { throw LocationError.denied }
                    if let location = update.location, location.horizontalAccuracy >= 0, location.horizontalAccuracy <= maxAccuracy {
                        return LocationFix(location)
                    }
                }
                throw LocationError.unavailable
            }
            group.addTask {
                try await Task.sleep(for: .seconds(timeout))
                throw LocationError.timeout
            }
            defer { group.cancelAll() }
            return try await group.next() ?? { throw LocationError.unavailable }()
        }
        lastFix = fix
        return fix
    }
}

extension LocationFix {
    nonisolated init(_ location: CLLocation) {
        self.init(
            coordinate: Coordinate(location.coordinate),
            horizontalAccuracy: location.horizontalAccuracy,
            course: location.course,
            speed: location.speed,
            timestamp: location.timestamp
        )
    }
}
