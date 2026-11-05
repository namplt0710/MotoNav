import MotoNavCore
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct ManeuverInfo: Equatable {
    var symbolName: String
    var instruction: String
    var distanceMeters: Double
    var stepIndex: Int?

    var distanceText: String { NavFormatters.distance(distanceMeters) }

    init(route: NavRoute, snapshot: NavSnapshot?) {
        if let s = snapshot, let j = s.nextStepIndex, route.steps.indices.contains(j) {
            let step = route.steps[j]
            symbolName = Self.safeSymbol(step.maneuver.symbolName)
            instruction = step.instruction.isEmpty ? "Tiếp tục" : step.instruction
            distanceMeters = s.distanceToNextStep
            stepIndex = j
        } else if let s = snapshot {
            symbolName = Maneuver.arrivalSymbolName
            instruction = "Đến \(route.destination.name)"
            distanceMeters = s.remainingMeters
            stepIndex = nil
        } else {
            let first = route.steps.first
            symbolName = Self.safeSymbol(first?.maneuver.symbolName ?? "arrow.up")
            instruction = first?.instruction.isEmpty == false ? first!.instruction : "Bắt đầu đi"
            distanceMeters = route.totalDistance
            stepIndex = 0
        }
    }

    static func safeSymbol(_ name: String) -> String {
        #if canImport(UIKit)
        return UIImage(systemName: name) == nil ? "arrow.up" : name
        #else
        return name
        #endif
    }
}

struct ManeuverBanner: View {
    let info: ManeuverInfo
    var compact = false
    var large = false

    var body: some View {
        if compact {
            VStack(spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: info.symbolName)
                        .font(.system(size: large ? 48 : 30, weight: .bold))
                    Text(info.distanceText)
                        .font(large ? .title.bold() : .title3.bold())
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
                Text(info.instruction)
                    .font(large ? .body : .footnote)
                    .lineLimit(large ? 3 : 2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        } else {
            HStack(spacing: 16) {
                Image(systemName: info.symbolName)
                    .font(.system(size: 44, weight: .bold))
                    .frame(width: 60)
                VStack(alignment: .leading, spacing: 2) {
                    Text(info.distanceText)
                        .font(.largeTitle.bold())
                        .monospacedDigit()
                    Text(info.instruction)
                        .font(.headline)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding()
            .background(Color.green.gradient, in: .rect(cornerRadius: 20))
        }
    }
}
