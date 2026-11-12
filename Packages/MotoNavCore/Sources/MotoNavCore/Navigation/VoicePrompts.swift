import Foundation

/// Câu đọc cho từng tín hiệu rung (cùng thời điểm với rung trên đồng hồ).
public enum VoicePrompts {
    public static func text(for cue: HapticCue, route: NavRoute, snapshot: NavSnapshot, language: VoiceLanguage) -> String? {
        switch cue {
        case .arrived:
            return language == .english ? "You have arrived at \(route.destination.name)." : "Bạn đã đến \(route.destination.name)."
        case .rerouted:
            return language == .english ? "Route recalculated." : "Đã tính lại tuyến."
        case .early(.arrival):
            let d = spokenDistance(snapshot.remainingMeters, language)
            return language == .english ? "In \(d), you will arrive at \(route.destination.name)." : "Còn \(d) nữa là đến \(route.destination.name)."
        case .early, .now:
            guard let j = snapshot.nextActionableStepIndex, route.steps.indices.contains(j) else { return nil }
            let instruction = sentence(route.steps[j], language)
            if case .now = cue { return instruction }
            let d = spokenDistance(snapshot.distanceToNextActionable, language)
            return language == .english ? "In \(d), \(lowerFirst(instruction))" : "\(d) nữa, \(lowerFirst(instruction))"
        }
    }

    public static func start(_ route: NavRoute, language: VoiceLanguage) -> String {
        language == .english ? "Starting navigation to \(route.destination.name)." : "Bắt đầu dẫn đường tới \(route.destination.name)."
    }

    /// Làm tròn cho dễ nghe: 50 m dưới 1 km, 0,1 km từ 1 km.
    public static func spokenDistance(_ meters: Double, _ language: VoiceLanguage) -> String {
        let m = max(meters, 0)
        if m < 950 {
            let r = max(Int((m / 50).rounded()) * 50, 50)
            return language == .english ? "\(r) meters" : "\(r) mét"
        }
        let tenths = Int((m / 100).rounded())
        let whole = tenths % 10 == 0
        if language == .english {
            return whole ? "\(tenths / 10) kilometers" : "\(tenths / 10).\(tenths % 10) kilometers"
        }
        return whole ? "\(tenths / 10) ki lô mét" : "\(tenths / 10) phẩy \(tenths % 10) ki lô mét"
    }

    static func sentence(_ step: StepDTO, _ language: VoiceLanguage) -> String {
        if language == .english {
            if let english = step.spokenEnglish, !english.isEmpty { return english }
            return fallbackEnglish(step.maneuver)
        }
        return step.instruction
    }

    static func fallbackEnglish(_ m: Maneuver) -> String {
        switch m {
        case .turnLeft, .turnSharpLeft: "Turn left."
        case .turnSlightLeft, .forkLeft, .rampLeft: "Bear left."
        case .turnRight, .turnSharpRight: "Turn right."
        case .turnSlightRight, .forkRight, .rampRight: "Bear right."
        case .uturnLeft, .uturnRight: "Make a U-turn."
        case .roundaboutLeft, .roundaboutRight: "Enter the roundabout."
        case .merge: "Merge."
        case .ferry, .ferryTrain: "Take the ferry."
        case .waypoint: "You have reached your stop."
        case .straight, .nameChange, .depart, .unspecified: "Continue straight."
        }
    }

    static func lowerFirst(_ s: String) -> String {
        guard let first = s.first else { return s }
        return first.lowercased() + s.dropFirst()
    }
}
