import SwiftUI

/// Chấm vị trí khi dẫn đường: nền trắng viền xanh, mũi tên xoay theo hướng đi — nổi rõ trên đường tuyến màu xanh.
struct NavPuck: View {
    let rotation: Double
    var size: CGFloat = 30

    var body: some View {
        ZStack {
            Circle()
                .fill(.white)
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            Circle()
                .strokeBorder(.blue, lineWidth: size * 0.09)
            Image(systemName: "location.north.fill")
                .font(.system(size: size * 0.5, weight: .bold))
                .foregroundStyle(.blue)
                .rotationEffect(.degrees(rotation))
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Vị trí của bạn")
    }
}
