import Foundation
import AVFAudio
import ShazamKit

/// Microphone capture: spectrum for the Apple TV, plus song recognition with ShazamKit.
nonisolated final class AudioCapture: NSObject, SHSessionDelegate, @unchecked Sendable {

    /// Called on the audio thread for every analysed buffer (~47 per second).
    var onPacket: ((LevelsPacket) -> Void)?
    /// Called on the main queue when ShazamKit recognises a song.
    var onTrack: ((TrackPacket) -> Void)?
    /// Called on the main queue with a readable ShazamKit problem, if any.
    var onShazamError: ((String) -> Void)?

    private let engine    = AVAudioEngine()
    private let processor = SpectrumProcessor()
    private let shazam    = SHSession()

    private let lock = NSLock()
    /// No recognition before this date (after a match, wait ~25 s).
    private var shazamPausedUntil = Date.distantPast
    /// Buffers of near-silence in a row: a gap between songs restarts recognition.
    private var quietBuffers = 0

    override init() {
        super.init()
        shazam.delegate = self
    }

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        // .measurement turns off automatic gain, so levels follow the real sound.
        try session.setCategory(.record, mode: .measurement)
        try session.setActive(true)

        let input  = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, time in
            self?.handle(buffer, at: time)
        }
        engine.prepare()
        try engine.start()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: – Audio thread

    private func handle(_ buffer: AVAudioPCMBuffer, at time: AVAudioTime) {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
        let packet = processor.process(samples: samples,
                                       count: Int(buffer.frameLength),
                                       sampleRate: buffer.format.sampleRate)
        onPacket?(packet)

        lock.lock()
        quietBuffers = packet.loudness < 0.04 ? quietBuffers + 1 : 0
        if quietBuffers > 40 { shazamPausedUntil = .distantPast }   // ~1 s of silence
        let listen = Date() >= shazamPausedUntil && packet.loudness > 0.08
        lock.unlock()

        if listen { shazam.matchStreamingBuffer(buffer, at: time) }
    }

    // MARK: – SHSessionDelegate

    func session(_ session: SHSession, didFind match: SHMatch) {
        guard let item = match.mediaItems.first else { return }
        lock.lock()
        shazamPausedUntil = Date().addingTimeInterval(25)
        lock.unlock()

        let track = TrackPacket(title: item.title ?? "", artist: item.artist ?? "")
        DispatchQueue.main.async { [weak self] in self?.onTrack?(track) }
    }

    func session(_ session: SHSession, didNotFindMatchFor signature: SHSignature, error: Error?) {
        guard let error else { return }   // no match: keep listening
        let message = (error as NSError).localizedDescription
        DispatchQueue.main.async { [weak self] in self?.onShazamError?(message) }
    }
}
