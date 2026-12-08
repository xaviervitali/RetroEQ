import Foundation
import AVFAudio
import Combine
import UIKit

@MainActor
final class EarModel: ObservableObject {

    @Published var bands = [Float](repeating: 0, count: LevelsPacket.bandCount)
    @Published var isRunning = false
    @Published var tvName: String?
    @Published var track: TrackPacket?
    @Published var problem: String?

    private let capture = AudioCapture()
    private let sender  = LevelSender()
    private var trackTimer: Timer?

    init() {
        Self.wire(capture: capture, sender: sender) { [weak self] bands in
            self?.bands = bands
        }
        sender.onConnectionChange = { [weak self] name in
            MainActor.assumeIsolated { self?.tvName = name }
        }
        capture.onTrack = { [weak self] track in
            MainActor.assumeIsolated {
                self?.track = track
                self?.sendTrack()
            }
        }
        capture.onShazamError = { [weak self] message in
            MainActor.assumeIsolated { self?.problem = "Shazam : " + message }
        }
    }

    /// Audio-thread wiring, kept out of the main actor on purpose.
    nonisolated private static func wire(capture: AudioCapture,
                                         sender: LevelSender,
                                         ui: @escaping @MainActor ([Float]) -> Void) {
        var frame = 0
        capture.onPacket = { packet in
            sender.send(packet.encoded())
            frame += 1
            if frame % 2 == 0 {
                let bands = packet.bands
                DispatchQueue.main.async { MainActor.assumeIsolated { ui(bands) } }
            }
        }
    }

    func toggle() {
        isRunning ? stop() : start()
    }

    func start() {
        problem = nil
        Task {
            guard await AVAudioApplication.requestRecordPermission() else {
                problem = "Accès au micro refusé : Réglages › RetroEQ Ear › Micro."
                return
            }
            do {
                try capture.start()
                sender.start()
                isRunning = true
                UIApplication.shared.isIdleTimerDisabled = true
                // UDP may drop a packet, and the TV may connect later: resend the title.
                trackTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.sendTrack() }
                }
            } catch {
                problem = "Micro indisponible : \(error.localizedDescription)"
            }
        }
    }

    func stop() {
        capture.stop()
        sender.stop()
        trackTimer?.invalidate()
        trackTimer = nil
        isRunning = false
        tvName = nil
        bands = [Float](repeating: 0, count: LevelsPacket.bandCount)
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func sendTrack() {
        if let track { sender.send(track.encoded()) }
    }
}
