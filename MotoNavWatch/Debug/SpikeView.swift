#if DEBUG
import CoreLocation
import SwiftUI
import WatchKit

struct SpikeView: View {
    @State private var model = SpikeModel()

    var body: some View {
        List {
            Section {
                Button(model.isRunning ? "Stop" : "Start") {
                    model.isRunning ? model.stop() : model.start()
                }
                .tint(model.isRunning ? .red : .green)
                Text("Số fix: \(model.fixCount)")
            }
            Section("Log") {
                ForEach(model.log.reversed()) { entry in
                    VStack(alignment: .leading) {
                        Text(entry.time, format: .dateTime.hour().minute().second())
                        Text("\(entry.state) · \(entry.event) · fix \(entry.fixes)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Spike")
    }
}

@Observable
final class SpikeModel {
    struct Entry: Identifiable {
        let id = UUID()
        let time: Date
        let state: String
        let event: String
        let fixes: Int
    }

    private(set) var isRunning = false
    private(set) var fixCount = 0
    private(set) var log: [Entry] = []

    private var serviceSession: CLServiceSession?
    private var backgroundSession: CLBackgroundActivitySession?
    private var locationTask: Task<Void, Never>?
    private var hapticTask: Task<Void, Never>?
    private var nextIsLeft = true

    func start() {
        isRunning = true
        fixCount = 0
        serviceSession = CLServiceSession(authorization: .whenInUse)
        backgroundSession = CLBackgroundActivitySession()
        record("start")

        locationTask = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.otherNavigation) {
                    if update.location != nil { self?.fixCount += 1 }
                }
            } catch {
                self?.record("lỗi GPS: \(error.localizedDescription)")
            }
        }

        hapticTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard let self, !Task.isCancelled else { return }
                WKInterfaceDevice.current().play(nextIsLeft ? .navigationLeftTurn : .navigationRightTurn)
                record(nextIsLeft ? "rung trái" : "rung phải")
                nextIsLeft.toggle()
            }
        }
    }

    func stop() {
        locationTask?.cancel()
        hapticTask?.cancel()
        backgroundSession?.invalidate()
        serviceSession?.invalidate()
        locationTask = nil
        hapticTask = nil
        backgroundSession = nil
        serviceSession = nil
        isRunning = false
        record("stop")
    }

    private func record(_ event: String) {
        log.append(Entry(time: .now, state: Self.stateName, event: event, fixes: fixCount))
    }

    private static var stateName: String {
        switch WKApplication.shared().applicationState {
        case .active: "active"
        case .inactive: "inactive"
        case .background: "background"
        @unknown default: "unknown"
        }
    }
}
#endif
