import ActivityKit
import Foundation
import MotoNavCore

final class LiveActivityController {
    private var activity: Activity<NavActivityAttributes>?
    private var lastState: NavActivityAttributes.ContentState?
    private var lastStep: Int??
    private var lastUpdate = Date.distantPast

    static let minDistanceChange = 20
    static let minInterval: TimeInterval = 3

    func start(route: NavRoute) {
        end(arrived: false)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            AppLog.nav.info("Live Activity bị tắt trong Cài đặt")
            return
        }
        let info = ManeuverInfo(route: route, snapshot: nil)
        let state = makeState(route: route, info: info, snapshot: nil, isRerouting: false)
        do {
            activity = try Activity.request(
                attributes: NavActivityAttributes(destinationName: route.destination.name),
                content: ActivityContent(state: state, staleDate: nil),
                pushType: nil
            )
            lastState = state
            lastStep = info.stepIndex
            lastUpdate = Date()
        } catch {
            AppLog.nav.error("Không bật được Live Activity: \(error.localizedDescription, privacy: .public)")
        }
    }

    func update(route: NavRoute, snapshot: NavSnapshot?, isRerouting: Bool, force: Bool = false) {
        guard let activity else { return }
        let info = ManeuverInfo(route: route, snapshot: snapshot)
        let state = makeState(route: route, info: info, snapshot: snapshot, isRerouting: isRerouting)
        let now = Date()
        let stepChanged = info.stepIndex != lastStep
        let reroutingChanged = state.isRerouting != lastState?.isRerouting
        let distanceChanged = abs(state.distanceToManeuver - (lastState?.distanceToManeuver ?? .max / 2)) >= Self.minDistanceChange
        guard force || stepChanged || reroutingChanged || distanceChanged else { return }
        guard force || now.timeIntervalSince(lastUpdate) >= Self.minInterval else { return }

        lastState = state
        lastStep = info.stepIndex
        lastUpdate = now
        let id = activity.id
        Task.detached {
            await Self.find(id)?.update(ActivityContent(state: state, staleDate: nil))
        }
    }

    func end(arrived: Bool) {
        guard let activity else { return }
        self.activity = nil
        let content = lastState.map { ActivityContent(state: $0, staleDate: nil) }
        lastState = nil
        lastStep = nil
        let id = activity.id
        let policy: ActivityUIDismissalPolicy = arrived ? .after(.now + 300) : .immediate
        Task.detached {
            await Self.find(id)?.end(content, dismissalPolicy: policy)
        }
    }

    private nonisolated static func find(_ id: String) -> Activity<NavActivityAttributes>? {
        Activity<NavActivityAttributes>.activities.first { $0.id == id }
    }

    private func makeState(route: NavRoute, info: ManeuverInfo, snapshot: NavSnapshot?, isRerouting: Bool) -> NavActivityAttributes.ContentState {
        let arrived = snapshot?.hasArrived == true
        return NavActivityAttributes.ContentState(
            symbolName: arrived ? Maneuver.arrivalSymbolName : info.symbolName,
            instruction: arrived ? "Đã đến \(route.destination.name)" : info.instruction,
            distanceToManeuver: arrived ? 0 : Int(info.distanceMeters.rounded()),
            remainingMeters: Int((snapshot?.remainingMeters ?? route.totalDistance).rounded()),
            eta: snapshot?.eta ?? Date().addingTimeInterval(Double(route.dto.durationSeconds)),
            isRerouting: isRerouting
        )
    }
}
