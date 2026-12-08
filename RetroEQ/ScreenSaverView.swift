import SwiftUI

/// Full-screen visualizer view.
/// Used both as the live preview in the main app and as the
/// root view of the Screen Saver Extension.
struct ScreenSaverView: View {
    @ObservedObject var analyzer: AudioAnalyzer
    @ObservedObject var settings: EQSettings

    var body: some View {
        ZStack {
            RetroBackdrop(colorScheme: settings.colorScheme,
                          energy: analyzer.isMediaPlaying ? 1 : 0.25)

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

        case .oscilloscope:
            OscilloscopeView(
                history:     analyzer.waveformHistory,
                colorScheme: settings.colorScheme
            )

        case .waterfall:
            WaterfallView(
                history:     analyzer.spectrumHistory,
                colorScheme: settings.colorScheme
            )

        case .ridges:
            RidgesView(
                history:     analyzer.spectrumHistory,
                colorScheme: settings.colorScheme
            )

        case .pulse:
            PulseRingsView(
                history:     analyzer.spectrumHistory,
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
                HStack {
                    Spacer()
                    LCDNowPlaying(title: analyzer.nowPlayingTitle,
                                  artist: analyzer.nowPlayingArtist,
                                  colorScheme: settings.colorScheme)
                        .padding(.horizontal, 40)
                        .padding(.top, 36)
                }
                Spacer()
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

// MARK: – LCD-style now-playing display

private struct LCDNowPlaying: View {
    let title: String
    let artist: String
    let colorScheme: EQColorScheme

    var body: some View {
        HStack(spacing: 16) {
            Text("▶")
                .font(.retro(22))
                .foregroundStyle(colorScheme.primaryColor)
            VStack(alignment: .leading, spacing: 4) {
                if !title.isEmpty {
                    Text(title.uppercased())
                        .font(.retro(24))
                        .foregroundStyle(colorScheme.primaryColor)
                }
                if !artist.isEmpty {
                    Text(artist.uppercased())
                        .font(.retro(17, weight: .medium))
                        .foregroundStyle(colorScheme.primaryColor.opacity(0.7))
                }
            }
            .lineLimit(1)
            .shadow(color: colorScheme.glowColor, radius: 6)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .frame(maxWidth: 620, alignment: .leading)
        .background(Color.black.opacity(0.6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(colorScheme.primaryColor.opacity(0.8), lineWidth: 2)
                .shadow(color: colorScheme.glowColor, radius: 8)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
