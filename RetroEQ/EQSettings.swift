import Foundation
import Combine

@MainActor
final class EQSettings: ObservableObject {

    private let defaults: UserDefaults

    // MARK: – Published settings

    @Published var style: VisualizerStyle = .frequencyBars {
        didSet { defaults.set(style.rawValue, forKey: "style") }
    }
    @Published var colorScheme: EQColorScheme = .neonCyan {
        didSet { defaults.set(colorScheme.rawValue, forKey: "colorScheme") }
    }
    @Published var barCount: Int = 24 {
        didSet { defaults.set(barCount, forKey: "barCount") }
    }
    @Published var showPeaks: Bool = true {
        didSet { defaults.set(showPeaks, forKey: "showPeaks") }
    }
    @Published var mirrored: Bool = false {
        didSet { defaults.set(mirrored, forKey: "mirrored") }
    }
    @Published var showNowPlaying: Bool = true {
        didSet { defaults.set(showNowPlaying, forKey: "showNowPlaying") }
    }

    // MARK: – Init

    init() {
        // App Group shared with the Screen Saver Extension
        let suite = "group.com.xaviervitali.RetroEQ"
        self.defaults = UserDefaults(suiteName: suite) ?? .standard

        // Load persisted values (didSet is NOT triggered inside a class init)
        if let raw = defaults.string(forKey: "style"),
           let v = VisualizerStyle(rawValue: raw) { style = v }

        if let raw = defaults.string(forKey: "colorScheme"),
           let v = EQColorScheme(rawValue: raw) { colorScheme = v }

        let bc = defaults.integer(forKey: "barCount")
        if bc > 0 { barCount = bc }

        if defaults.object(forKey: "showPeaks") != nil {
            showPeaks = defaults.bool(forKey: "showPeaks")
        }
        if defaults.object(forKey: "mirrored") != nil {
            mirrored = defaults.bool(forKey: "mirrored")
        }
        if let snp = defaults.object(forKey: "showNowPlaying") as? Bool {
            showNowPlaying = snp
        }

        #if DEBUG
        // Debug only: `-RetroEQStyle Cascade` at launch picks a style without the remote
        // (screenshots from Xcode or devicectl). Not persisted.
        if let raw = UserDefaults.standard.string(forKey: "RetroEQStyle"),
           let v = VisualizerStyle(rawValue: raw) { style = v }
        #endif
    }
}
