import Foundation
import AVFAudio
import MediaPlayer

/// Detects Apple TV playback and drives a procedural EQ animation that
/// reacts to the playback state.
///
/// tvOS does not let an app read another app's audio or Now Playing info, so:
/// - the Music app is read through the system music player (state, title,
///   artist), after the user allows media library access;
/// - any other app (Spotify, YouTube…) is only detected as "audio is
///   playing" through `AVAudioSession.isOtherAudioPlaying`, with no title.
@MainActor
final class AudioAnalyzer: ObservableObject {

    static let bandCount = 32

    @Published var amplitudes: [CGFloat]     = Array(repeating: 0.01, count: bandCount)
    @Published var peakAmplitudes: [CGFloat] = Array(repeating: 0,    count: bandCount)
    @Published var waveformSamples: [CGFloat] = Array(repeating: 0,   count: 128)
    @Published var isMediaPlaying: Bool = false
    @Published var nowPlayingTitle: String  = ""
    @Published var nowPlayingArtist: String = ""

    private var animTimer: Timer?
    private var npTimer: Timer?
    private var phase: CGFloat  = 0
    private var energy: CGFloat = 0.2
    private var targetEnergy: CGFloat = 0.2
    private var peakHold: [Int] = Array(repeating: 0, count: bandCount)

    private let musicPlayer = MPMusicPlayerController.systemMusicPlayer
    private var libraryAuthorized = false
    private var observers: [NSObjectProtocol] = []

    // MARK: – Lifecycle

    func startMonitoring() {
        // Ambient + mix: never interrupt the audio of the app playing in the background.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])

        observeMusicApp()
        requestLibraryAccess()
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

        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        musicPlayer.endGeneratingPlaybackNotifications()
    }

    // MARK: – Now Playing detection

    private func requestLibraryAccess() {
        switch MPMediaLibrary.authorizationStatus() {
        case .authorized:
            libraryAuthorized = true
        case .notDetermined:
            MPMediaLibrary.requestAuthorization { status in
                Task { @MainActor [weak self] in
                    self?.libraryAuthorized = (status == .authorized)
                    self?.checkNowPlaying()
                }
            }
        default:
            libraryAuthorized = false
        }
    }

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
        var musicPlaying = false
        var title = ""
        var artist = ""
        if libraryAuthorized {
            musicPlaying = musicPlayer.playbackState == .playing
            if musicPlaying, let item = musicPlayer.nowPlayingItem {
                title  = item.title  ?? ""
                artist = item.artist ?? ""
            }
        }

        // 2. Any other app: only a yes/no signal, no metadata.
        let otherAudio = AVAudioSession.sharedInstance().isOtherAudioPlaying

        isMediaPlaying   = musicPlaying || otherAudio
        nowPlayingTitle  = title
        nowPlayingArtist = artist
        targetEnergy     = isMediaPlaying ? 0.88 : 0.18
    }

    // MARK: – Animation tick (called at ~60 fps)

    private func tick() {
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

        // Peak hold & decay
        for i in 0..<count {
            if newAmps[i] >= peakAmplitudes[i] {
                peakAmplitudes[i] = newAmps[i]
                peakHold[i] = 40          // hold for 40 frames ≈ 0.67 s
            } else if peakHold[i] > 0 {
                peakHold[i] -= 1
            } else {
                peakAmplitudes[i] = max(newAmps[i], peakAmplitudes[i] - 0.007)
            }
        }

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
