import Foundation
import Testing
@testable import MotoNavCore

struct ManeuverTests {
    private func decode(_ raw: String) throws -> Maneuver {
        try JSONDecoder().decode(Maneuver.self, from: Data("\"\(raw)\"".utf8))
    }

    @Test(arguments: [
        ("TURN_LEFT", Maneuver.turnLeft, HapticKind.left, "arrow.turn.up.left"),
        ("TURN_SHARP_LEFT", .turnSharpLeft, .left, "arrow.turn.up.left"),
        ("TURN_SLIGHT_LEFT", .turnSlightLeft, .left, "arrow.up.left"),
        ("RAMP_LEFT", .rampLeft, .left, "arrow.up.left"),
        ("FORK_LEFT", .forkLeft, .left, "arrow.up.left"),
        ("TURN_RIGHT", .turnRight, .right, "arrow.turn.up.right"),
        ("TURN_SHARP_RIGHT", .turnSharpRight, .right, "arrow.turn.up.right"),
        ("TURN_SLIGHT_RIGHT", .turnSlightRight, .right, "arrow.up.right"),
        ("RAMP_RIGHT", .rampRight, .right, "arrow.up.right"),
        ("FORK_RIGHT", .forkRight, .right, "arrow.up.right"),
        ("UTURN_LEFT", .uturnLeft, .generic, "arrow.uturn.left"),
        ("UTURN_RIGHT", .uturnRight, .generic, "arrow.uturn.right"),
        ("ROUNDABOUT_LEFT", .roundaboutLeft, .generic, "arrow.triangle.turn.up.right.circle"),
        ("ROUNDABOUT_RIGHT", .roundaboutRight, .generic, "arrow.triangle.turn.up.right.circle"),
        ("MERGE", .merge, .generic, "arrow.triangle.merge"),
        ("FERRY", .ferry, .generic, "ferry"),
        ("FERRY_TRAIN", .ferryTrain, .generic, "ferry"),
        ("STRAIGHT", .straight, .none, "arrow.up"),
        ("NAME_CHANGE", .nameChange, .none, "arrow.up"),
        ("DEPART", .depart, .none, "location.north.line"),
        ("MANEUVER_UNSPECIFIED", .unspecified, .none, "arrow.up"),
    ])
    func decodesTable(raw: String, maneuver: Maneuver, kind: HapticKind, symbol: String) throws {
        let m = try decode(raw)
        #expect(m == maneuver)
        #expect(m.hapticKind == kind)
        #expect(m.symbolName == symbol)
    }

    @Test func unknownBecomesUnspecified() throws {
        #expect(try decode("FOO") == .unspecified)
        #expect(Maneuver(googleValue: nil) == .unspecified)
    }

    @Test func encodesRawValue() throws {
        let data = try JSONEncoder().encode(Maneuver.turnLeft)
        #expect(String(decoding: data, as: UTF8.self) == "\"TURN_LEFT\"")
    }
}
