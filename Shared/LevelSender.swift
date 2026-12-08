import Foundation
import Network

/// Finds RetroEQ on the Apple TV (Bonjour `_retroeq._udp`) and sends it UDP packets.
/// Used by both senders: RetroEQ Ear (iPhone) and RetroEQ Mac.
nonisolated final class LevelSender: @unchecked Sendable {

    /// Called on the main queue with the Apple TV name, or nil when disconnected.
    var onConnectionChange: ((String?) -> Void)?

    private let queue = DispatchQueue(label: "RetroEQ.sender.network")
    private var browser: NWBrowser?
    private var connection: NWConnection?
    private var ready = false

    func start() {
        queue.async { self.startBrowsing() }
    }

    func stop() {
        queue.async {
            self.browser?.cancel()
            self.browser = nil
            self.drop()
        }
    }

    func send(_ data: Data) {
        queue.async {
            guard self.ready, let connection = self.connection else { return }
            connection.send(content: data, completion: .idempotent)
        }
    }

    // MARK: – Private (network queue)

    private func startBrowsing() {
        guard browser == nil else { return }
        let browser = NWBrowser(for: .bonjour(type: LevelsPacket.serviceType, domain: nil),
                                using: .udp)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            self?.pick(from: results)
        }
        browser.stateUpdateHandler = { [weak self] state in
            if case .failed = state {
                self?.browser?.cancel()
                self?.browser = nil
                self?.queue.asyncAfter(deadline: .now() + 3) { self?.startBrowsing() }
            }
        }
        browser.start(queue: queue)
        self.browser = browser
    }

    private func pick(from results: Set<NWBrowser.Result>) {
        guard let result = results.first else { drop(); return }
        if let current = connection, current.endpoint == result.endpoint { return }
        drop()

        var name = "Apple TV"
        if case let .service(serviceName, _, _, _) = result.endpoint { name = serviceName }

        let connection = NWConnection(to: result.endpoint, using: .udp)
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.ready = true
                DispatchQueue.main.async { self.onConnectionChange?(name) }
            case .failed, .cancelled:
                if self.connection === connection { self.drop() }
            default:
                break
            }
        }
        connection.start(queue: queue)
        self.connection = connection
    }

    private func drop() {
        let wasConnected = connection != nil
        connection?.cancel()
        connection = nil
        ready = false
        if wasConnected {
            DispatchQueue.main.async { self.onConnectionChange?(nil) }
        }
    }
}
