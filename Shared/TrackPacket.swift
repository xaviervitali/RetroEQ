import Foundation

/// Song recognised by the iPhone (ShazamKit), sent as a small JSON UDP packet.
nonisolated struct TrackPacket: Codable, Sendable, Equatable {
    var type: String = "track"
    var title: String
    var artist: String

    init(title: String, artist: String) {
        self.title  = title
        self.artist = artist
    }

    init?(data: Data) {
        guard data.first == UInt8(ascii: "{"),
              let decoded = try? JSONDecoder().decode(TrackPacket.self, from: data),
              decoded.type == "track" else { return nil }
        self = decoded
    }

    func encoded() -> Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }
}
