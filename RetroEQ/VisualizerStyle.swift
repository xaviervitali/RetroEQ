import SwiftUI

enum VisualizerStyle: String, CaseIterable, Identifiable {
    case frequencyBars = "Batons"
    case neonWave      = "Ondes"
    case vuMeter       = "VU Mètre"
    case circular      = "Circulaire"
    case oscilloscope  = "Oscilloscope"
    case waterfall     = "Cascade"
    case ridges        = "Crêtes"
    case pulse         = "Pulsations"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .frequencyBars: return "chart.bar.fill"
        case .neonWave:      return "waveform"
        case .vuMeter:       return "gauge.medium"
        case .circular:      return "circle.hexagonpath.fill"
        case .oscilloscope:  return "waveform.path.ecg.rectangle"
        case .waterfall:     return "square.grid.3x3.fill"
        case .ridges:        return "mountain.2.fill"
        case .pulse:         return "dot.radiowaves.left.and.right"
        }
    }
}
