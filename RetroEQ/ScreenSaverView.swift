import SwiftUI

/// Full-screen visualizer view.
/// Used both as the live preview in the main app and as the
/// root view of the Screen Saver Extension.
struct ScreenSaverView: View {
    @ObservedObject var analyzer: AudioAnalyzer
    @ObservedObject var settings: EQSettings

    /// Shown after a short delay without any sender, so it never flickers
    /// at launch or on a dropped packet.
    @State private var showConnectPrompt = false

    var body: some View {
        ZStack {
            RetroBackdrop(colorScheme: settings.colorScheme,
                          energy: analyzer.isMediaPlaying ? 1 : 0.25)

            visualizer
                .padding(paddingForStyle)
                .opacity(showConnectPrompt ? 0.3 : 1)

            if settings.showNowPlaying {
                nowPlayingOverlay
            }

            if showConnectPrompt {
                ConnectPrompt(colorScheme: settings.colorScheme)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(.easeInOut(duration: 0.5), value: showConnectPrompt)
        .task(id: analyzer.isLiveInput) {
            if analyzer.isLiveInput {
                showConnectPrompt = false
            } else {
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { showConnectPrompt = true }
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

// MARK: – "No sender" prompt

private struct ConnectPrompt: View {
    let colorScheme: EQColorScheme

    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: "antenna.radiowaves.left.and.right.slash")
                .font(.system(size: 54, weight: .bold))
                .foregroundStyle(colorScheme.primaryColor)
                .shadow(color: colorScheme.glowColor, radius: 12)

            Text("AUCUN ÉMETTEUR CONNECTÉ")
                .font(.retro(34, weight: .black))
                .foregroundStyle(colorScheme.primaryColor)
                .shadow(color: colorScheme.glowColor, radius: 10)

            VStack(alignment: .leading, spacing: 12) {
                step("1", "Ouvrez RetroEQ Mac sur votre Mac, ou RetroEQ Ear sur votre iPhone.")
                step("2", "Vérifiez qu'il est sur le même réseau que l'Apple TV.")
                step("3", "Lancez de la musique : l'animation suivra le son.")
            }
            .padding(.top, 6)

            Text("En attendant, l'animation est simulée.")
                .font(.retro(16, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
                .padding(.top, 4)
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 44)
        .frame(maxWidth: 820)
        .background(Color.black.opacity(0.72))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(colorScheme.primaryColor.opacity(0.8), lineWidth: 2)
                .shadow(color: colorScheme.glowColor, radius: 10)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func step(_ number: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(number)
                .font(.retro(22, weight: .black))
                .foregroundStyle(.black)
                .frame(width: 34, height: 34)
                .background(colorScheme.primaryColor)
                .clipShape(RoundedRectangle(cornerRadius: 4))
            Text(text)
                .font(.retro(21, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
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
