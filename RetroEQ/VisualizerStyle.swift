import SwiftUI

enum VisualizerStyle: String, CaseIterable, Identifiable {
    case frequencyBars = "Batons"
    case neonWave      = "Ondes"
    case vuMeter       = "VU Mètre"
    case circular      = "Circulaire"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .frequencyBars: return "chart.bar.fill"
        case .neonWave:      return "waveform"
        case .vuMeter:       return "gauge.medium"
        case .circular:      return "circle.hexagonpath.fill"
        }
    }
}
