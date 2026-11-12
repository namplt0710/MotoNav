import MotoNavCore
import SwiftUI

struct WatchArrivalView: View {
    let name: String
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: Maneuver.arrivalSymbolName)
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(.green)
            Text("Đã đến nơi")
                .font(.title3.bold())
            Text(name)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            Button("Xong", action: onDone)
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .handGestureShortcut(.primaryAction)
        }
    }
}
