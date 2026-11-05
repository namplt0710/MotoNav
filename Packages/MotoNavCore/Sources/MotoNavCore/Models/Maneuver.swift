public enum HapticKind: String, Codable, Hashable, Sendable {
    case left, right, generic, arrival, none
}

public enum Maneuver: String, Codable, Hashable, Sendable, CaseIterable {
    case turnLeft = "TURN_LEFT"
    case turnSharpLeft = "TURN_SHARP_LEFT"
    case turnSlightLeft = "TURN_SLIGHT_LEFT"
    case rampLeft = "RAMP_LEFT"
    case forkLeft = "FORK_LEFT"
    case turnRight = "TURN_RIGHT"
    case turnSharpRight = "TURN_SHARP_RIGHT"
    case turnSlightRight = "TURN_SLIGHT_RIGHT"
    case rampRight = "RAMP_RIGHT"
    case forkRight = "FORK_RIGHT"
    case uturnLeft = "UTURN_LEFT"
    case uturnRight = "UTURN_RIGHT"
    case roundaboutLeft = "ROUNDABOUT_LEFT"
    case roundaboutRight = "ROUNDABOUT_RIGHT"
    case merge = "MERGE"
    case ferry = "FERRY"
    case ferryTrain = "FERRY_TRAIN"
    case straight = "STRAIGHT"
    case nameChange = "NAME_CHANGE"
    case depart = "DEPART"
    case unspecified = "MANEUVER_UNSPECIFIED"

    public static let arrivalSymbolName = "flag.checkered"

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? ""
        self = Maneuver(rawValue: raw) ?? .unspecified
    }

    public init(googleValue: String?) {
        self = googleValue.flatMap(Maneuver.init(rawValue:)) ?? .unspecified
    }

    public var symbolName: String {
        switch self {
        case .turnLeft, .turnSharpLeft: "arrow.turn.up.left"
        case .turnSlightLeft, .rampLeft, .forkLeft: "arrow.up.left"
        case .turnRight, .turnSharpRight: "arrow.turn.up.right"
        case .turnSlightRight, .rampRight, .forkRight: "arrow.up.right"
        case .uturnLeft: "arrow.uturn.left"
        case .uturnRight: "arrow.uturn.right"
        case .roundaboutLeft, .roundaboutRight: "arrow.triangle.turn.up.right.circle"
        case .merge: "arrow.triangle.merge"
        case .ferry, .ferryTrain: "ferry"
        case .straight, .nameChange, .unspecified: "arrow.up"
        case .depart: "location.north.line"
        }
    }

    public var hapticKind: HapticKind {
        switch self {
        case .turnLeft, .turnSharpLeft, .turnSlightLeft, .rampLeft, .forkLeft: .left
        case .turnRight, .turnSharpRight, .turnSlightRight, .rampRight, .forkRight: .right
        case .uturnLeft, .uturnRight, .roundaboutLeft, .roundaboutRight, .merge, .ferry, .ferryTrain: .generic
        case .straight, .nameChange, .depart, .unspecified: .none
        }
    }
}
