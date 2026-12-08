import Foundation
import Accelerate

/// Turns audio samples (iPhone microphone or Mac system audio) into 32 log-spaced bands (40 Hz…16 kHz, 0…1)
/// with a slow automatic gain, plus a short waveform. Runs on the audio thread.
nonisolated final class SpectrumProcessor {

    private let fftSize = 2048
    private let log2n: vDSP_Length = 11
    private let fftSetup: FFTSetup
    private let window: [Float]

    private var ring: [Float]
    private var magnitudes: [Float]
    private var real: [Float]
    private var imag: [Float]

    /// Loudest band level seen recently, in dB (auto gain reference).
    private var referenceDb: Float = -30
    private let dynamicRangeDb: Float = 45

    init() {
        fftSetup   = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        window     = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized,
                                 count: fftSize, isHalfWindow: false)
        ring       = [Float](repeating: 0, count: fftSize)
        magnitudes = [Float](repeating: 0, count: fftSize / 2)
        real       = [Float](repeating: 0, count: fftSize / 2)
        imag       = [Float](repeating: 0, count: fftSize / 2)
    }

    deinit { vDSP_destroy_fftsetup(fftSetup) }

    func process(samples: UnsafePointer<Float>, count: Int, sampleRate: Double) -> LevelsPacket {
        // Keep the last `fftSize` samples.
        let n = min(count, fftSize)
        ring.removeFirst(n)
        ring.append(contentsOf: UnsafeBufferPointer(start: samples + (count - n), count: n))

        // Loudness (RMS in dBFS mapped to 0…1 over -60…-10 dBFS)
        let rms = vDSP.rootMeanSquare(UnsafeBufferPointer(start: samples, count: count))
        let rmsDb = 20 * log10(max(rms, 1e-7))
        let loudness = min(1, max(0, (rmsDb + 60) / 50))

        // FFT
        let windowed = vDSP.multiply(ring, window)
        real.withUnsafeMutableBufferPointer { rp in
            imag.withUnsafeMutableBufferPointer { ip in
                var split = DSPSplitComplex(realp: rp.baseAddress!, imagp: ip.baseAddress!)
                windowed.withUnsafeBufferPointer { wp in
                    wp.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: fftSize / 2) {
                        vDSP_ctoz($0, 2, &split, 1, vDSP_Length(fftSize / 2))
                    }
                }
                vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                vDSP_zvmags(&split, 1, &magnitudes, 1, vDSP_Length(fftSize / 2))
            }
        }

        // Log-spaced bands, with +3 dB/octave tilt so highs are not always tiny.
        let bandCount = LevelsPacket.bandCount
        let binHz = sampleRate / Double(fftSize)
        let fMin = 40.0, fMax = min(16_000.0, sampleRate / 2)
        var bandDb = [Float](repeating: -120, count: bandCount)
        for b in 0..<bandCount {
            let lo = fMin * pow(fMax / fMin, Double(b)     / Double(bandCount))
            let hi = fMin * pow(fMax / fMin, Double(b + 1) / Double(bandCount))
            let loBin = max(1, Int(lo / binHz))
            let hiBin = min(magnitudes.count - 1, max(loBin, Int(hi / binHz)))
            var sum: Float = 0
            for k in loBin...hiBin { sum += magnitudes[k] }
            let mean = sum / Float(hiBin - loBin + 1)
            let centre = sqrt(lo * hi)
            bandDb[b] = 10 * log10(mean + 1e-12) + 3 * Float(log2(centre / fMin))
        }

        // Slow auto gain: follow the loudest band up quickly, down slowly.
        let loudest = bandDb.max() ?? -120
        if loudest > referenceDb {
            referenceDb += (loudest - referenceDb) * 0.3
        } else {
            referenceDb -= 0.08
        }
        referenceDb = max(referenceDb, 15)   // floor: silence stays dark

        let bands = bandDb.map { db -> Float in
            let v = (db - (referenceDb - dynamicRangeDb)) / dynamicRangeDb
            return pow(min(1, max(0, v)), 1.6)
        }

        // Waveform: last 1024 samples, every 8th, scaled by loudness.
        let peak = max(vDSP.maximumMagnitude(ring), 1e-4)
        let gain = loudness / peak
        let waveform = stride(from: fftSize - 1024, to: fftSize, by: 8).map { ring[$0] * gain }

        return LevelsPacket(loudness: loudness, bands: bands, waveform: waveform)
    }
}
