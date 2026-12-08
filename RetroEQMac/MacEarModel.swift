import Foundation
import Combine

/// Mac sender: system audio → spectrum → UDP to RetroEQ on the Apple TV.
@MainActor
final class MacEarModel: ObservableObject {

    @Published var bands = [Float](repeating: 0, count: LevelsPacket.bandCount)
    @Published var isRunning = false
    @Published var tvName: String?
    @Published var track: TrackPacket?
    @Published var problem: String?
    /// True after a few seconds of total silence while something should play:
    /// usually means the audio recording permission was refused.
    @Published var hearsNothing = false

    private let tap       = SystemAudioTap()
    private let sender    = LevelSender()
    private let listener  = TrackListener()
    private var trackTimer: Timer?

    init() {
        Self.wire(tap: tap, sender: sender, listener: listener,
                  ui: { [weak self] bands, silent in
                      self?.bands = bands
                      if self?.hearsNothing != silent { self?.hearsNothing = silent }
                  })
        sender.onConnectionChange = { [weak self] name in
            MainActor.assumeIsolated { self?.tvName = name }
        }
        listener.onTrack = { [weak self] track in
            MainActor.assumeIsolated {
                self?.track = track
                self?.sendTrack()
            }
        }
        listener.onError = { [weak self] message in
            MainActor.assumeIsolated { self?.problem = "Shazam : " + message }
        }
        tap.onFailure = { [weak self] error in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.problem = "Capture interrompue : \(error.localizedDescription)"
                    self?.stop()
                }
            }
        }
        // Menu bar utility: start listening at launch, not when the menu first opens.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.start() }
        }
    }

    /// Audio-queue wiring, kept out of the main actor on purpose.
    nonisolated private static func wire(tap: SystemAudioTap,
                                         sender: LevelSender,
                                         listener: TrackListener,
                                         ui: @escaping @MainActor ([Float], Bool) -> Void) {
        let processor = SpectrumProcessor()
        var frame = 0
        var silentFrames = 0
        tap.onSamples = { samples, count, sampleRate in
            let packet = processor.process(samples: samples, count: count, sampleRate: sampleRate)
            sender.send(packet.encoded())
            listener.feed(samples, count: count, sampleRate: sampleRate, loudness: packet.loudness)

            silentFrames = packet.loudness == 0 ? silentFrames + 1 : 0
            frame += 1
            if frame % 3 == 0 {   // ~30 UI updates per second is plenty for the menu
                let bands = packet.bands
                let silent = silentFrames > 500   // ~5 s of digital silence
                DispatchQueue.main.async { MainActor.assumeIsolated { ui(bands, silent) } }
            }
        }
    }

    func toggle() {
        isRunning ? stop() : start()
    }

    func start() {
        problem = nil
        do {
            try tap.start()
        } catch {
            problem = "Capture impossible : \(error.localizedDescription)"
            return
        }
        sender.start()
        isRunning = true
        // UDP may drop a packet, and the TV may connect later: resend the title.
        trackTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sendTrack() }
        }
    }

    func stop() {
        tap.stop()
        sender.stop()
        trackTimer?.invalidate()
        trackTimer = nil
        isRunning = false
        tvName = nil
        hearsNothing = false
        bands = [Float](repeating: 0, count: LevelsPacket.bandCount)
    }

    private func sendTrack() {
        if let track { sender.send(track.encoded()) }
    }
}
