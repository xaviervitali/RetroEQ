import Foundation
import Combine
import AVFAudio
import MediaPlayer

/// Detects Apple TV playback and drives a procedural EQ animation that
/// reacts to the playback state.
///
/// tvOS does not let an app read another app's audio or Now Playing info, so:
/// - the Music app is read through the system music player (state, title,
///   artist); tvOS has no MPMediaLibrary, so there is no permission prompt;
/// - any other app (Spotify, YouTube…) is only detected as "audio is
///   playing" through `AVAudioSession.isOtherAudioPlaying`, with no title.
@MainActor
final class AudioAnalyzer: ObservableObject {

    static let bandCount = 32

    @Published var amplitudes: [CGFloat]     = Array(repeating: 0.01, count: bandCount)
    @Published var peakAmplitudes: [CGFloat] = Array(repeating: 0,    count: bandCount)
    @Published var waveformSamples: [CGFloat] = Array(repeating: 0,   count: 128)

    static let historyLength = 64
    static let waveformHistoryLength = 6
    /// Last spectra, oldest first (one per tick, ~1 s at 60 fps).
    private(set) var spectrumHistory: [[CGFloat]] = []
    /// Last waveforms, oldest first, for the oscilloscope persistence.
    private(set) var waveformHistory: [[CGFloat]] = []
    @Published var isMediaPlaying: Bool = false
    @Published var nowPlayingTitle: String  = ""
    @Published var nowPlayingArtist: String = ""
    /// True while a sender (RetroEQ Mac or RetroEQ Ear) is sending real audio levels.
    @Published var isLiveInput: Bool = false

    private var animTimer: Timer?
    private var npTimer: Timer?
    private var phase: CGFloat  = 0
    private var energy: CGFloat = 0.2
    private var targetEnergy: CGFloat = 0.2
    private var peakHold: [Int] = Array(repeating: 0, count: bandCount)

    private let musicPlayer = MPMusicPlayerController.systemMusicPlayer
    private var observers: [NSObjectProtocol] = []

    // Real levels from a sender (Mac system audio or iPhone microphone)
    private let receiver = LiveLevelsReceiver()
    private var livePacket: LevelsPacket?
    private var lastLiveDate: Date = .distantPast
    private var systemPlaying = false
    /// Song recognised by the sender (ShazamKit), used when the Music app gives no title.
    private var liveTrack: TrackPacket?

    // MARK: – Lifecycle

    func startMonitoring() {
        // Ambient + mix: never interrupt the audio of the app playing in the background.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])

        receiver.onPacket = { [weak self] packet in
            self?.livePacket   = packet
            self?.lastLiveDate = Date()
        }
        receiver.onTrack = { [weak self] track in
            guard let self, self.liveTrack != track else { return }
            self.liveTrack = track
            self.checkNowPlaying()
        }
        receiver.start()

        observeMusicApp()
        checkNowPlaying()
        npTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.checkNowPlaying() }
        }
        animTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.tick() }
        }
    }

    func stopMonitoring() {
        animTimer?.invalidate()
        npTimer?.invalidate()
        animTimer = nil
        npTimer   = nil

        receiver.stop()
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        musicPlayer.endGeneratingPlaybackNotifications()
    }

    // MARK: – Now Playing detection

    /// Reacts at once to Music app changes instead of waiting for the next poll.
    private func observeMusicApp() {
        musicPlayer.beginGeneratingPlaybackNotifications()
        let names: [Notification.Name] = [
            .MPMusicPlayerControllerPlaybackStateDidChange,
            .MPMusicPlayerControllerNowPlayingItemDidChange,
            AVAudioSession.silenceSecondaryAudioHintNotification,
        ]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.checkNowPlaying() }
            }
        }
    }

    private func checkNowPlaying() {
        // 1. Music app: playback state, title and artist.
        let musicPlaying = musicPlayer.playbackState == .playing
        var title = ""
        var artist = ""
        if musicPlaying, let item = musicPlayer.nowPlayingItem {
            title  = item.title  ?? ""
            artist = item.artist ?? ""
        }

        // 1b. Otherwise, the song the sender recognised (while it is still sending).
        if title.isEmpty, let track = liveTrack,
           Date().timeIntervalSince(lastLiveDate) < 15 {
            title  = track.title
            artist = track.artist
        }

        // 2. Any other app: only a yes/no signal, no metadata.
        let otherAudio = AVAudioSession.sharedInstance().isOtherAudioPlaying

        systemPlaying    = musicPlaying || otherAudio
        if !isLiveInput { isMediaPlaying = systemPlaying }
        nowPlayingTitle  = title
        nowPlayingArtist = artist
        targetEnergy     = systemPlaying ? 0.88 : 0.18
    }

    // MARK: – Animation tick (called at ~60 fps)

    private func tick() {
        let live = Date().timeIntervalSince(lastLiveDate) < 0.5 ? livePacket : nil
        if isLiveInput != (live != nil) { isLiveInput = (live != nil) }

        if let live {
            liveTick(live)
        } else {
            simulatedTick()
        }
        updatePeaks()
        recordHistory()
    }

    /// Real spectrum from a sender: fast attack, smoothed release.
    private func liveTick(_ packet: LevelsPacket) {
        let playing = systemPlaying || packet.loudness > 0.08
        if isMediaPlaying != playing { isMediaPlaying = playing }

        var newAmps = amplitudes
        for i in 0..<Self.bandCount {
            let target = CGFloat(packet.bands[i])
            let current = newAmps[i]
            let rate: CGFloat = target > current ? 0.6 : 0.18
            newAmps[i] = max(0.01, current + (target - current) * rate)
        }
        amplitudes = newAmps
        energy = CGFloat(packet.loudness)

        let previous = waveformSamples
        waveformSamples = (0..<128).map { i in
            previous[i] + (CGFloat(packet.waveform[i]) - previous[i]) * 0.5
        }
    }

    private func simulatedTick() {
        let speed: CGFloat = isMediaPlaying ? 0.072 : 0.014
        phase  += speed
        energy += (targetEnergy - energy) * 0.04

        let count = Self.bandCount
        var newAmps = [CGFloat](repeating: 0, count: count)

        for i in 0..<count {
            let t = CGFloat(i) / CGFloat(count - 1)

            // Realistic frequency shape: bass boost, mid-presence, high rolloff
            let shape = freqShape(t: t)

            // Layered sine oscillators for organic motion
            let sig = oscillators(t: t, phase: phase)

            // Micro-transients during playback
            let jitter: CGFloat = isMediaPlaying ? CGFloat.random(in: 0.88...1.12) : 1.0

            newAmps[i] = max(0.01, sig * shape * energy * jitter)
        }
        amplitudes = newAmps

        // Waveform (mono, -1…1 range)
        waveformSamples = (0..<128).map { i in
            let x = CGFloat(i) / 127.0
            let w1 =  sin(x * .pi * 3.0  + phase * 1.5) * 0.40
            let w2 =  sin(x * .pi * 7.0  - phase * 0.9) * 0.30
            let w3 =  sin(x * .pi * 13.0 + phase * 2.2) * 0.18
            let w4 =  sin(x * .pi * 1.5  - phase * 0.4) * 0.12
            return (w1 + w2 + w3 + w4) * energy
        }
    }

    /// Keeps the last spectra and waveforms for the styles that draw time
    /// (Cascade, Crêtes, Pulsations, Oscilloscope). Not published: views read it
    /// when `amplitudes` changes, which happens on the same tick.
    private func recordHistory() {
        spectrumHistory.append(amplitudes)
        if spectrumHistory.count > Self.historyLength {
            spectrumHistory.removeFirst(spectrumHistory.count - Self.historyLength)
        }
        waveformHistory.append(waveformSamples)
        if waveformHistory.count > Self.waveformHistoryLength {
            waveformHistory.removeFirst(waveformHistory.count - Self.waveformHistoryLength)
        }
    }

    /// Peak hold & decay, for both live and simulated levels.
    private func updatePeaks() {
        let newAmps = amplitudes
        for i in 0..<Self.bandCount {
            if newAmps[i] >= peakAmplitudes[i] {
                peakAmplitudes[i] = newAmps[i]
                peakHold[i] = 40          // hold for 40 frames ≈ 0.67 s
            } else if peakHold[i] > 0 {
                peakHold[i] -= 1
            } else {
                peakAmplitudes[i] = max(newAmps[i], peakAmplitudes[i] - 0.007)
            }
        }
    }

    // MARK: – Helpers

    /// Frequency-response curve roughly matching music energy distribution.
    private func freqShape(t: CGFloat) -> CGFloat {
        switch t {
        case ..<0.12: return 0.55 + t * 3.0           // sub-bass rise
        case ..<0.35: return 0.91 + (t - 0.12) * 0.4  // bass / low-mid peak
        case ..<0.65: return 1.00 - (t - 0.35) * 0.9  // mid roll-off
        default:      return 0.73 - (t - 0.65) * 1.4  // high-freq roll-off
        }
    }

    /// Four overlapping sines produce complex, music-like motion.
    private func oscillators(t: CGFloat, phase: CGFloat) -> CGFloat {
        let w1 = sin(phase * 1.10 + t * 7.3)  * 0.45
        let w2 = sin(phase * 0.62 + t * 4.1 + 1.2) * 0.30
        let w3 = sin(phase * 1.83 + t * 11.7 + 2.7) * 0.15
        let w4 = sin(phase * 0.31 + t * 2.9  + 0.8) * 0.10
        return (w1 + w2 + w3 + w4) * 0.5 + 0.5   // normalise to 0…1
    }
}
