import MotoNavCore
import SwiftUI

/// Trang thứ hai khi dẫn đường (vuốt lên hoặc xoay núm): thông tin chuyến và nút kết thúc riêng.
struct TripControlsView: View {
    @Environment(WatchModel.self) private var model
    let route: NavRoute
    let onEnd: () -> Void

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(spacing: 8) {
                Text(route.destination.name)
                    .font(.headline)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                if let s = model.session.snapshot {
                    Text("Đến \(NavFormatters.eta(s.eta)) · còn \(NavFormatters.distance(s.remainingMeters))")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(TrafficEstimate.isJam(model.session.trafficFactor) ? .orange : .secondary)
                    if let next = route.remainingStops(after: s.progressMeters).first {
                        Label("Dừng tiếp: \(next.name)", systemImage: "mappin.circle")
                            .font(.caption2)
                            .lineLimit(1)
                    }
                }
                if model.settings.voiceEnabled {
                    Button {
                        model.voiceMuted.toggle()
                        if model.voiceMuted { model.voice.stop() }
                    } label: {
                        Label(model.voiceMuted ? "Bật tiếng" : "Tắt tiếng", systemImage: model.voiceMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    }
                    .handGestureShortcut(.primaryAction)
                }
                Button(role: .destructive, action: onEnd) {
                    Label("Kết thúc chuyến đi", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .controlSize(.large)
            }
            .padding(.horizontal, 4)
        }
    }
}
