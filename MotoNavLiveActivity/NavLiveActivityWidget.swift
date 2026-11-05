import ActivityKit
import SwiftUI
import WidgetKit

struct NavLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NavActivityAttributes.self) { context in
            Text(context.state.instruction)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { Text(context.state.instruction) }
            } compactLeading: {
                Image(systemName: context.state.symbolName)
            } compactTrailing: {
                Text("\(context.state.distanceToManeuver) m")
            } minimal: {
                Image(systemName: context.state.symbolName)
            }
        }
    }
}
