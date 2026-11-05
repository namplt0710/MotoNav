import MotoNavCore
import WatchKit

final class WatchHapticPlayer {
    static let repeatDelay: Duration = .milliseconds(600)

    func play(_ cue: HapticCue) {
        switch cue {
        case .early(let kind):
            if let type = Self.type(for: kind) { play(type) }
        case .now(let kind):
            guard let type = Self.type(for: kind) else { return }
            play(type)
            Task {
                try? await Task.sleep(for: Self.repeatDelay)
                play(type)
            }
        case .arrived:
            play(.success)
        case .rerouted:
            play(.retry)
        }
    }

    func playTest() {
        play(.notification)
    }

    private func play(_ type: WKHapticType) {
        WKInterfaceDevice.current().play(type)
    }

    static func type(for kind: HapticKind) -> WKHapticType? {
        switch kind {
        case .left: .navigationLeftTurn
        case .right: .navigationRightTurn
        case .generic: .navigationGenericManeuver
        case .arrival: .notification
        case .none: nil
        }
    }
}
