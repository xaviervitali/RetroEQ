import Foundation

/// Audio levels sent to the Apple TV over UDP by RetroEQ Ear (iPhone) or RetroEQ Mac.
///
/// Layout, little-endian:
///   "REQ1" (4 bytes) · loudness Float32 · 32 bands Float32 · 128 waveform Float32
nonisolated struct LevelsPacket: Sendable {
    static let serviceType = "_retroeq._udp"
    static let bandCount   = 32
    static let waveCount   = 128
    private static let magic: [UInt8] = Array("REQ1".utf8)
    static let byteCount = 4 + 4 * (1 + bandCount + waveCount)

    /// Overall loudness, 0…1.
    var loudness: Float
    /// Spectrum from 40 Hz to 16 kHz, log-spaced, each 0…1.
    var bands: [Float]
    /// Recent waveform, -1…1.
    var waveform: [Float]

    init(loudness: Float, bands: [Float], waveform: [Float]) {
        self.loudness = loudness
        self.bands    = bands
        self.waveform = waveform
    }

    init?(data: Data) {
        guard data.count == Self.byteCount, Array(data.prefix(4)) == Self.magic else { return nil }
        var floats = [Float](repeating: 0, count: 1 + Self.bandCount + Self.waveCount)
        _ = floats.withUnsafeMutableBytes { data.dropFirst(4).copyBytes(to: $0) }
        loudness = floats[0]
        bands    = Array(floats[1...Self.bandCount])
        waveform = Array(floats[(1 + Self.bandCount)...])
    }

    func encoded() -> Data {
        var data = Data(Self.magic)
        let floats = [loudness] + padded(bands, Self.bandCount) + padded(waveform, Self.waveCount)
        floats.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }

    private func padded(_ a: [Float], _ n: Int) -> [Float] {
        a.count >= n ? Array(a.prefix(n)) : a + [Float](repeating: 0, count: n - a.count)
    }
}
