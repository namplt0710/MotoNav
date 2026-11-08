import SwiftUI

@main
struct MotoNavApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            SplashGate { HomeView() }
                .environment(model)
                .task { await model.bootstrap() }
        }
    }
}
