import SwiftUI

@main
struct MotoNavWatchApp: App {
    @State private var model: WatchModel

    init() {
        let model = WatchModel()
        _model = State(initialValue: model)
        IntentBridge.handler = model
    }

    var body: some Scene {
        WindowGroup {
            SplashGate { WatchHomeView() }
                .environment(model)
                .task { await model.bootstrap() }
                .onOpenURL { url in Task { await model.open(url) } }
        }
    }
}
