import Foundation
import CoreAudio
import AudioToolbox

/// Captures everything the Mac plays (Spotify, Music, YouTube in a browser…)
/// with a Core Audio process tap (macOS 14.4+), mixed down to mono.
///
/// Needs only the "audio recording" permission (NSAudioCaptureUsageDescription),
/// not screen recording. If the user refuses, the tap still runs but delivers silence.
nonisolated final class SystemAudioTap: @unchecked Sendable {

    enum TapError: LocalizedError {
        case coreAudio(String, OSStatus)
        var errorDescription: String? {
            switch self {
            case let .coreAudio(step, status): return "\(step) (Core Audio \(status))"
            }
        }
    }

    /// Called on the tap queue with mono samples and the sample rate.
    var onSamples: ((UnsafePointer<Float>, Int, Double) -> Void)?
    /// Called on the tap queue when the capture had to stop (device gone, etc.).
    var onFailure: ((Error) -> Void)?

    private let queue = DispatchQueue(label: "RetroEQ.mac.tap", qos: .userInteractive)
    private var tapID       = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private var sampleRate: Double = 48_000
    private var mono = [Float](repeating: 0, count: 4096)
    private var outputListener: AudioObjectPropertyListenerBlock?

    // MARK: – Public

    func start() throws {
        try queue.sync { try self.startOnQueue() }
        listenForOutputChanges()
    }

    func stop() {
        stopListeningForOutputChanges()
        queue.sync { self.teardown() }
    }

    // MARK: – Setup (tap queue)

    private func startOnQueue() throws {
        teardown()

        // 1. A tap on every process, mixed to stereo. Unmuted: the music keeps playing.
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.name = "RetroEQ"
        description.isPrivate = true
        description.muteBehavior = .unmuted

        var tap = AudioObjectID(kAudioObjectUnknown)
        try check(AudioHardwareCreateProcessTap(description, &tap), "Création du tap audio")
        tapID = tap

        var format = AudioStreamBasicDescription()
        try getProperty(tap, kAudioTapPropertyFormat, &format, "Lecture du format du tap")
        sampleRate = format.mSampleRate > 0 ? format.mSampleRate : 48_000
        let interleaved = format.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0
        let channels = Int(max(1, format.mChannelsPerFrame))

        // 2. A private aggregate device clocked by the current output, holding the tap.
        let outputUID = try defaultOutputUID()
        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "RetroEQ Tap",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapDriftCompensationKey: true,
                kAudioSubTapUIDKey: description.uuid.uuidString,
            ]],
        ]
        var device = AudioObjectID(kAudioObjectUnknown)
        try check(AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &device),
                  "Création du périphérique agrégé")
        aggregateID = device

        // 3. Read the input side of the aggregate (= the tap), on our serial queue.
        var proc: AudioDeviceIOProcID?
        try check(AudioDeviceCreateIOProcIDWithBlock(&proc, device, queue) { [weak self] _, input, _, _, _ in
            self?.handle(input, interleaved: interleaved, channels: channels)
        }, "Création du callback audio")
        procID = proc
        try check(AudioDeviceStart(device, proc), "Démarrage de la capture")
    }

    private func teardown() {
        if aggregateID != kAudioObjectUnknown {
            if let procID {
                AudioDeviceStop(aggregateID, procID)
                AudioDeviceDestroyIOProcID(aggregateID, procID)
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
        }
        procID = nil
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
    }

    // MARK: – Audio (tap queue)

    private func handle(_ input: UnsafePointer<AudioBufferList>, interleaved: Bool, channels: Int) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let first = buffers.first, let firstData = first.mData else { return }

        let frames: Int
        if interleaved {
            frames = Int(first.mDataByteSize) / (MemoryLayout<Float>.size * channels)
        } else {
            frames = Int(first.mDataByteSize) / MemoryLayout<Float>.size
        }
        guard frames > 0 else { return }
        if mono.count < frames { mono = [Float](repeating: 0, count: frames) }

        mono.withUnsafeMutableBufferPointer { out in
            if interleaved {
                let src = firstData.assumingMemoryBound(to: Float.self)
                let scale = 1 / Float(channels)
                for f in 0..<frames {
                    var sum: Float = 0
                    for c in 0..<channels { sum += src[f * channels + c] }
                    out[f] = sum * scale
                }
            } else {
                let planes = buffers.compactMap { $0.mData?.assumingMemoryBound(to: Float.self) }
                let scale = 1 / Float(max(1, planes.count))
                for f in 0..<frames {
                    var sum: Float = 0
                    for p in planes { sum += p[f] }
                    out[f] = sum * scale
                }
            }
            onSamples?(UnsafePointer(out.baseAddress!), frames, sampleRate)
        }
    }

    // MARK: – Output device changes (AirPods connected, etc.)

    private var defaultOutputAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)

    private func listenForOutputChanges() {
        guard outputListener == nil else { return }
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            // Already on `queue`: rebuild the aggregate on the new output.
            guard let self else { return }
            do { try self.startOnQueue() } catch { self.onFailure?(error) }
        }
        outputListener = listener
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject),
                                            &defaultOutputAddress, queue, listener)
    }

    private func stopListeningForOutputChanges() {
        guard let listener = outputListener else { return }
        AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject),
                                               &defaultOutputAddress, queue, listener)
        outputListener = nil
    }

    // MARK: – Helpers

    private func defaultOutputUID() throws -> String {
        var device = AudioObjectID(kAudioObjectUnknown)
        try getProperty(AudioObjectID(kAudioObjectSystemObject),
                        kAudioHardwarePropertyDefaultOutputDevice, &device,
                        "Lecture de la sortie audio")
        var uid: Unmanaged<CFString>?
        try getProperty(device, kAudioDevicePropertyDeviceUID, &uid, "Lecture de l'identifiant de la sortie")
        guard let uid else { throw TapError.coreAudio("Sortie audio sans identifiant", -1) }
        return uid.takeRetainedValue() as String
    }

    private func getProperty<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                                _ value: inout T, _ step: String) throws {
        var address = AudioObjectPropertyAddress(mSelector: selector,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0)
        }
        try check(status, step)
    }

    private func check(_ status: OSStatus, _ step: String) throws {
        guard status == noErr else { throw TapError.coreAudio(step, status) }
    }
}
