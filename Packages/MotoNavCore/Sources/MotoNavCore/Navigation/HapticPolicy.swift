public enum HapticCue: Hashable, Sendable, CustomStringConvertible {
    case early(HapticKind)
    case now(HapticKind)
    case arrived
    case rerouted

    public var description: String {
        switch self {
        case .early(let kind): "early(\(kind.rawValue))"
        case .now(let kind): "now(\(kind.rawValue))"
        case .arrived: "arrived"
        case .rerouted: "rerouted"
        }
    }
}

public struct HapticPolicy: Sendable {
    private(set) var firedEarly: Set<Int> = []
    private(set) var firedNow: Set<Int> = []
    private(set) var arrivalEarlyFired = false
    private(set) var arrivedFired = false

    public init() {}

    public mutating func reset() {
        self = HapticPolicy()
    }

    public mutating func cues(for s: NavSnapshot, settings: NavSettings) -> [HapticCue] {
        if s.hasArrived {
            guard !arrivedFired else { return [] }
            arrivedFired = true
            arrivalEarlyFired = true
            return [.arrived]
        }
        guard !s.isOffRoute else { return [] }

        var cues: [HapticCue] = []
        let early = Double(settings.earlyHapticDistance)
        let now = Double(settings.nowHapticDistance)

        if let j = s.nextActionableStepIndex {
            let d = s.distanceToNextActionable
            if d <= now && !firedNow.contains(j) {
                cues.append(.now(s.nextActionableKind))
                firedNow.insert(j)
                firedEarly.insert(j)
            } else if d <= early && !firedEarly.contains(j) {
                cues.append(.early(s.nextActionableKind))
                firedEarly.insert(j)
            }
        }

        if !arrivalEarlyFired && s.remainingMeters <= early {
            arrivalEarlyFired = true
            cues.append(.early(.arrival))
        }
        return cues
    }
}
