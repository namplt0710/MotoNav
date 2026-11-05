import ActivityKit
import MotoNavCore
import SwiftUI
import WidgetKit

struct NavLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NavActivityAttributes.self) { context in
            LockScreenView(state: context.state, destination: context.attributes.destinationName, isStale: context.isStale)
                .activityBackgroundTint(.black.opacity(0.75))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            let stale = context.isStale
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    ManeuverIcon(state: state, size: 36)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(NavFormatters.distance(state.distanceToManeuver))
                        .font(.title2.bold())
                        .monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(stale ? stoppedText : state.isRerouting ? "Đang tính lại tuyến…" : state.instruction)
                            .font(.headline)
                            .lineLimit(2)
                        Text(summary(state))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                ManeuverIcon(state: state, size: 16)
            } compactTrailing: {
                Text(NavFormatters.distance(state.distanceToManeuver))
                    .font(.caption.bold())
                    .monospacedDigit()
            } minimal: {
                ManeuverIcon(state: state, size: 16)
            }
        }
    }
}

private func summary(_ state: NavActivityAttributes.ContentState) -> String {
    "Đến \(NavFormatters.eta(state.eta)) · \(NavFormatters.distance(state.remainingMeters))"
}

private struct ManeuverIcon: View {
    let state: NavActivityAttributes.ContentState
    let size: CGFloat

    var body: some View {
        Image(systemName: state.isRerouting ? "arrow.triangle.2.circlepath" : state.symbolName)
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(state.isRerouting ? .orange : .green)
    }
}

private let stoppedText = "MotoNav đã ngừng dẫn đường. Mở app để tiếp tục."

private struct LockScreenView: View {
    let state: NavActivityAttributes.ContentState
    let destination: String
    var isStale = false

    var body: some View {
        HStack(spacing: 16) {
            ManeuverIcon(state: state, size: 40)
                .frame(width: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(NavFormatters.distance(state.distanceToManeuver))
                    .font(.largeTitle.bold())
                    .monospacedDigit()
                Text(isStale ? stoppedText : state.isRerouting ? "Đang tính lại tuyến…" : state.instruction)
                    .font(.headline)
                    .lineLimit(2)
                Text(summary(state))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .opacity(isStale ? 0.6 : 1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding()
    }
}

#Preview("Lock screen", as: .content, using: NavActivityAttributes(destinationName: "Landmark 81")) {
    NavLiveActivityWidget()
} contentStates: {
    NavActivityAttributes.ContentState(symbolName: "arrow.turn.up.left", instruction: "Rẽ trái vào Điện Biên Phủ", distanceToManeuver: 120, remainingMeters: 3200, eta: .now.addingTimeInterval(780), isRerouting: false)
}
