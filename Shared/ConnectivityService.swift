import Foundation
import MotoNavCore
import Observation
import WatchConnectivity

@Observable
final class ConnectivityService {
    private(set) var isReachable = false
    private(set) var isPaired = false
    private(set) var isWatchAppInstalled = false
    private(set) var isActivated = false

    var onMessage: (SyncMessage) -> Void = { _ in }
    var onContext: (SyncContext) -> Void = { _ in }

    @ObservationIgnored private var delegate: SessionDelegate?

    func activate() {
        guard WCSession.isSupported(), delegate == nil else { return }
        let delegate = SessionDelegate { [weak self] event in
            Task { @MainActor in self?.handle(event) }
        }
        self.delegate = delegate
        WCSession.default.delegate = delegate
        WCSession.default.activate()
    }

    func send(_ message: SyncMessage) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else {
            AppLog.sync.error("WCSession chưa sẵn sàng, bỏ qua \(String(describing: message).prefix(40), privacy: .public)")
            return
        }
        let data: Data
        do { data = try message.encoded() } catch {
            AppLog.sync.error("Mã hoá message lỗi: \(error.localizedDescription, privacy: .public)")
            return
        }
        let session = WCSession.default
        if session.isReachable {
            session.sendMessageData(data, replyHandler: nil) { error in
                AppLog.sync.error("sendMessageData lỗi, chuyển sang transferUserInfo: \(error.localizedDescription, privacy: .public)")
                WCSession.default.transferUserInfo(["payload": data])
            }
        } else {
            session.transferUserInfo(["payload": data])
        }
    }

    func publish(_ context: SyncContext) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        do {
            try WCSession.default.updateApplicationContext(["payload": context.encoded()])
            AppLog.sync.info("Đã publish context (favorites=\(context.favorites.count), pending=\(context.pendingRoute != nil))")
        } catch {
            AppLog.sync.error("updateApplicationContext lỗi: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func handle(_ event: SessionDelegate.Event) {
        switch event {
        case .state(let activated, let reachable, let paired, let installed):
            isActivated = activated
            isReachable = reachable
            isPaired = paired
            isWatchAppInstalled = installed
        case .message(let data):
            do {
                onMessage(try SyncMessage.decode(data))
            } catch {
                AppLog.sync.error("Giải mã message lỗi: \(error.localizedDescription, privacy: .public)")
            }
        case .context(let data):
            do {
                onContext(try SyncContext.decode(data))
            } catch {
                AppLog.sync.error("Giải mã context lỗi: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}

private nonisolated final class SessionDelegate: NSObject, WCSessionDelegate, @unchecked Sendable {
    enum Event: Sendable {
        case state(activated: Bool, reachable: Bool, paired: Bool, installed: Bool)
        case message(Data)
        case context(Data)
    }

    private let emit: @Sendable (Event) -> Void

    init(emit: @escaping @Sendable (Event) -> Void) {
        self.emit = emit
    }

    private func emitState(_ session: WCSession) {
        #if os(iOS)
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        #else
        let paired = true
        let installed = true
        #endif
        emit(.state(activated: session.activationState == .activated, reachable: session.isReachable, paired: paired, installed: installed))
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?) {
        if let error { AppLog.sync.error("Kích hoạt WCSession lỗi: \(error.localizedDescription, privacy: .public)") }
        emitState(session)
        if let data = session.receivedApplicationContext["payload"] as? Data {
            emit(.context(data))
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        emitState(session)
    }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {
        emitState(session)
    }

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        emitState(session)
    }
    #endif

    func session(_ session: WCSession, didReceiveMessageData messageData: Data) {
        emit(.message(messageData))
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if let data = applicationContext["payload"] as? Data { emit(.context(data)) }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let data = userInfo["payload"] as? Data { emit(.message(data)) }
    }
}
