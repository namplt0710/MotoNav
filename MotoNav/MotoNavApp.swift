import SwiftUI

@main
struct MotoNavApp: App {
    @State private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let model = AppModel()
        _model = State(initialValue: model)
        IntentBridge.handler = model
    }

    var body: some Scene {
        WindowGroup {
            SplashGate { HomeView() }
                .environment(model)
                .task { await model.bootstrap() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { model.appBecameActive() }
                }
        }
    }
}
