import SwiftUI

@main
struct MotoNavWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            SplashGate { WatchHomeView() }
                .environment(model)
                .task { await model.bootstrap() }
        }
    }
}
