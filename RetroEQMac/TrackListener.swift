import Foundation
import AVFAudio
import ShazamKit

/// Recognises the song playing on the Mac with ShazamKit, so the Apple TV can show
/// the title even for Spotify or a browser (tvOS only knows it for the Music app).
///
/// Same pacing as the iPhone app: listen while there is sound, pause ~25 s after
/// a match, and listen again right away after a silence (the next song).
nonisolated final class TrackListener: NSObject, SHSessionDelegate, @unchecked Sendable {

    /// Called on the main queue when a song is recognised.
    var onTrack: ((TrackPacket) -> Void)?
    /// Called on the main queue with a readable ShazamKit problem.
    var onError: ((String) -> Void)?

    private let session = SHSession()
    private let lock = NSLock()
    private var pausedUntil = Date.distantPast
    private var quietBuffers = 0
    private var format: AVAudioFormat?

    override init() {
        super.init()
        session.delegate = self
    }

    /// Called on the audio queue with mono samples and their loudness (0…1).
    func feed(_ samples: UnsafePointer<Float>, count: Int, sampleRate: Double, loudness: Float) {
        lock.lock()
        quietBuffers = loudness < 0.04 ? quietBuffers + 1 : 0
        if quietBuffers > 80 { pausedUntil = .distantPast }   // ~1 s of silence
        let listen = Date() >= pausedUntil && loudness > 0.08
        lock.unlock()
        guard listen else { return }

        if format?.sampleRate != sampleRate {
            format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)
        }
        guard let format,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let channel = buffer.floatChannelData?[0] else { return }
        channel.update(from: samples, count: count)
        buffer.frameLength = AVAudioFrameCount(count)
        session.matchStreamingBuffer(buffer, at: nil)
    }

    // MARK: – SHSessionDelegate

    func session(_ session: SHSession, didFind match: SHMatch) {
        guard let item = match.mediaItems.first else { return }
        lock.lock()
        pausedUntil = Date().addingTimeInterval(25)
        lock.unlock()

        let track = TrackPacket(title: item.title ?? "", artist: item.artist ?? "")
        DispatchQueue.main.async { [weak self] in self?.onTrack?(track) }
    }

    func session(_ session: SHSession, didNotFindMatchFor signature: SHSignature, error: Error?) {
        guard let error else { return }   // no match: keep listening
        let message = (error as NSError).localizedDescription
        DispatchQueue.main.async { [weak self] in self?.onError?(message) }
    }
}
