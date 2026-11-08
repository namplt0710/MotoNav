import SwiftUI

// Chưa dựng nội dung khi splash còn hiện: màn chính có sheet luôn mở, sheet sẽ đè lên overlay.
struct SplashGate<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var showing = true

    var body: some View {
        ZStack {
            if showing {
                SplashView()
                    .transition(.opacity)
            } else {
                content()
                    .transition(.opacity)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(1.1))
            withAnimation(.easeOut(duration: 0.3)) { showing = false }
        }
    }
}

private struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    #if os(watchOS)
    private let logoSize: CGFloat = 80
    private let titleFont = Font.headline
    #else
    private let logoSize: CGFloat = 200
    private let titleFont = Font.largeTitle.bold()
    #endif

    var body: some View {
        ZStack {
            Color("SplashBackground")
                .ignoresSafeArea()
            Image("SplashLogo")
                .resizable()
                .frame(width: logoSize, height: logoSize)
                .scaleEffect(appeared && !reduceMotion ? 1.06 : 1)
                .overlay(alignment: .bottom) {
                    Text("MotoNav")
                        .font(titleFont)
                        .foregroundStyle(.white)
                        .fixedSize()
                        .opacity(appeared ? 1 : 0)
                        .offset(y: logoSize * 0.28)
                }
                .accessibilityElement()
                .accessibilityLabel("MotoNav")
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.6)) { appeared = true }
        }
    }
}
