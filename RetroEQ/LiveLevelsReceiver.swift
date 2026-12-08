import Foundation
import Network

/// Advertises RetroEQ on the local network (Bonjour `_retroeq._udp`) and
/// receives the audio levels measured by a sender (RetroEQ Mac or RetroEQ Ear).
/// Everything runs on the main queue.
final class LiveLevelsReceiver {

    var onPacket: ((LevelsPacket) -> Void)?
    var onTrack: ((TrackPacket) -> Void)?

    private var listener: NWListener?
    private var connections: [NWConnection] = []
    private var restartWork: DispatchWorkItem?

    func start() {
        guard listener == nil else { return }
        do {
            let listener = try NWListener(using: .udp)
            listener.service = NWListener.Service(type: LevelsPacket.serviceType)
            listener.newConnectionHandler = { [weak self] connection in
                self?.accept(connection)
            }
            listener.stateUpdateHandler = { [weak self] state in
                if case .failed = state { self?.scheduleRestart() }
            }
            listener.start(queue: .main)
            self.listener = listener
        } catch {
            scheduleRestart()
        }
    }

    func stop() {
        restartWork?.cancel()
        listener?.cancel()
        listener = nil
        connections.forEach { $0.cancel() }
        connections.removeAll()
    }

    private func scheduleRestart() {
        stop()
        let work = DispatchWorkItem { [weak self] in self?.start() }
        restartWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    private func accept(_ connection: NWConnection) {
        connections.append(connection)
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            switch state {
            case .failed, .cancelled:
                self?.connections.removeAll { $0 === connection }
            default:
                break
            }
        }
        connection.start(queue: .main)
        receive(on: connection)
    }

    private func receive(on connection: NWConnection) {
        connection.receiveMessage { [weak self, weak connection] data, _, _, error in
            if let data, let packet = LevelsPacket(data: data) {
                self?.onPacket?(packet)
            } else if let data, let track = TrackPacket(data: data) {
                self?.onTrack?(track)
            }
            if error == nil, let connection {
                self?.receive(on: connection)
            }
        }
    }
}
