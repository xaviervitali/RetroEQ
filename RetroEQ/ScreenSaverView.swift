import SwiftUI

/// Full-screen visualizer view.
/// Used both as the live preview in the main app and as the
/// root view of the Screen Saver Extension.
struct ScreenSaverView: View {
    @ObservedObject var analyzer: AudioAnalyzer
    @ObservedObject var settings: EQSettings

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            visualizer
                .padding(paddingForStyle)

            if settings.showNowPlaying {
                nowPlayingOverlay
            }
        }
    }

    // MARK: – Visualizer switch

    @ViewBuilder
    private var visualizer: some View {
        switch settings.style {
        case .frequencyBars:
            FrequencyBarsView(
                amplitudes:     analyzer.amplitudes,
                peakAmplitudes: analyzer.peakAmplitudes,
                colorScheme:    settings.colorScheme,
                barCount:       settings.barCount,
                showPeaks:      settings.showPeaks,
                mirrored:       settings.mirrored
            )

        case .neonWave:
            NeonWaveView(
                samples:     analyzer.waveformSamples,
                colorScheme: settings.colorScheme
            )

        case .vuMeter:
            VUMeterView(
                amplitudes:  analyzer.amplitudes,
                colorScheme: settings.colorScheme
            )

        case .circular:
            CircularSpectrumView(
                amplitudes:  analyzer.amplitudes,
                colorScheme: settings.colorScheme
            )
        }
    }

    // MARK: – Now-playing overlay (bottom-right)

    @ViewBuilder
    private var nowPlayingOverlay: some View {
        let hasTitle  = !analyzer.nowPlayingTitle.isEmpty
        let hasArtist = !analyzer.nowPlayingArtist.isEmpty

        if hasTitle || hasArtist {
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        if hasTitle {
                            Text(analyzer.nowPlayingTitle)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.75))
                        }
                        if hasArtist {
                            Text(analyzer.nowPlayingArtist)
                                .font(.system(size: 17))
                                .foregroundStyle(.white.opacity(0.40))
                        }
                    }
                    .padding(.horizontal, 30)
                    .padding(.bottom, 28)
                }
            }
        }
    }

    // MARK: – Layout helpers

    private var paddingForStyle: EdgeInsets {
        switch settings.style {
        case .vuMeter: return EdgeInsets(top: 60, leading: 60, bottom: 60, trailing: 60)
        default:       return EdgeInsets(top: 0,  leading: 0,  bottom: 0,  trailing: 0)
        }
    }
}
