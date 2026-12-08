import SwiftUI

// MARK: – Main settings + preview screen

struct ContentView: View {
    @StateObject private var analyzer = AudioAnalyzer()
    @StateObject private var settings = EQSettings()

    var body: some View {
        HStack(spacing: 0) {
            // ── Left panel: settings ──────────────────────────────────────
            ScrollView {
                SettingsPanelContent(analyzer: analyzer, settings: settings)
                    .padding(50)
            }
            .frame(width: 480)
            .background(
                LinearGradient(colors: [Color(red: 0.10, green: 0.04, blue: 0.20),
                                        Color(red: 0.05, green: 0.02, blue: 0.12)],
                               startPoint: .top, endPoint: .bottom)
            )
            .overlay(alignment: .trailing) {
                Rectangle()
                    .fill(settings.colorScheme.primaryColor)
                    .frame(width: 2)
                    .shadow(color: settings.colorScheme.glowColor, radius: 10)
            }

            // ── Right side: live preview ──────────────────────────────────
            ScreenSaverView(analyzer: analyzer, settings: settings)
        }
        .background(Color.black)
        .ignoresSafeArea()
        .onAppear  { analyzer.startMonitoring() }
        .onDisappear { analyzer.stopMonitoring() }
    }
}

// MARK: – Settings panel content

private struct SettingsPanelContent: View {
    @ObservedObject var analyzer: AudioAnalyzer
    @ObservedObject var settings: EQSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {

            // App title
            VStack(alignment: .leading, spacing: 6) {
                Text("RETRO·EQ")
                    .font(.retro(46, weight: .black))
                    .foregroundStyle(LinearGradient(colors: settings.colorScheme.gradient.reversed(),
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: settings.colorScheme.glowColor, radius: 14)
                Text("ÉCONOMISEUR D'ÉCRAN · TVOS")
                    .font(.retro(13, weight: .semibold))
                    .foregroundStyle(settings.colorScheme.primaryColor.opacity(0.8))
                    .kerning(1.5)
            }

            // Now playing badge
            NowPlayingBadge(analyzer: analyzer)

            divider

            // Visualizer style
            sectionLabel("Visualisation")
            VStack(spacing: 6) {
                ForEach(VisualizerStyle.allCases) { style in
                    StyleRow(style: style,
                             isSelected: settings.style == style,
                             primaryColor: settings.colorScheme.primaryColor) {
                        settings.style = style
                    }
                }
            }

            divider

            // Colour palette
            sectionLabel("Palette de couleurs")
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(EQColorScheme.allCases) { scheme in
                    ColorPaletteButton(scheme: scheme,
                                       isSelected: settings.colorScheme == scheme) {
                        settings.colorScheme = scheme
                    }
                }
            }

            // Style-specific options
            if settings.style == .frequencyBars {
                divider
                BarOptions(settings: settings)
            }

            divider

            // General options
            sectionLabel("Options")
            Toggle("Afficher le titre en cours", isOn: $settings.showNowPlaying)
                .tint(settings.colorScheme.primaryColor)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(settings.colorScheme.primaryColor.opacity(0.35))
            .frame(height: 1)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.retro(13))
            .foregroundStyle(settings.colorScheme.primaryColor)
            .textCase(.uppercase)
            .kerning(1.8)
    }
}

// MARK: – Now playing badge

private struct NowPlayingBadge: View {
    @ObservedObject var analyzer: AudioAnalyzer

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 8) {
            Circle()
                .fill(analyzer.isMediaPlaying ? Color.green : Color.gray)
                .frame(width: 7, height: 7)
                .animation(.easeInOut(duration: 0.4), value: analyzer.isMediaPlaying)

            Group {
                if analyzer.isMediaPlaying && !analyzer.nowPlayingTitle.isEmpty {
                    Text(analyzer.nowPlayingTitle)
                } else {
                    Text(analyzer.isMediaPlaying ? "En lecture" : "Aucune lecture détectée")
                }
            }
            .font(.retro(14, weight: .medium))
            .foregroundStyle(.white.opacity(0.85))
            .lineLimit(1)
        }

        Text(analyzer.isLiveInput ? "🎤 iPhone connecté · son réel"
                                  : "🎤 iPhone non connecté · animation simulée")
            .font(.retro(13, weight: .medium))
            .foregroundStyle(analyzer.isLiveInput ? Color.green : Color.white.opacity(0.55))
            .animation(.easeInOut(duration: 0.3), value: analyzer.isLiveInput)
        }
    }
}

// MARK: – Style picker row

private struct StyleRow: View {
    let style: VisualizerStyle
    let isSelected: Bool
    let primaryColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: style.systemImage)
                    .font(.title3)
                    .foregroundStyle(isSelected ? primaryColor : .white.opacity(0.6))
                    .frame(width: 28)

                Text(style.rawValue)
                    .font(.retro(19, weight: isSelected ? .bold : .regular))
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.7))

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(primaryColor)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(isSelected ? primaryColor.opacity(0.12) : .clear)
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
    }
}

// MARK: – Colour palette button

private struct ColorPaletteButton: View {
    let scheme: EQColorScheme
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                LinearGradient(
                    colors: scheme.gradient,
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 22)
                .cornerRadius(4)
                .shadow(color: isSelected ? scheme.glowColor.opacity(0.8) : .clear, radius: 6)

                Text(scheme.rawValue)
                    .font(.retro(13, weight: .medium))
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.7))
                    .lineLimit(1)
            }
            .padding(10)
            .background(isSelected ? Color.white.opacity(0.10) : .clear)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? scheme.primaryColor : .clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: – Bar-specific options

private struct BarOptions: View {
    @ObservedObject var settings: EQSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Options des bâtons")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.75))
                .textCase(.uppercase)
                .kerning(1.8)

            // Bar count picker
            VStack(alignment: .leading, spacing: 8) {
                Text("Nombre de barres : \(settings.barCount)")
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.75))

                HStack(spacing: 10) {
                    ForEach([8, 16, 24, 32], id: \.self) { count in
                        Button(String(count)) {
                            settings.barCount = count
                        }
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            settings.barCount == count
                                ? settings.colorScheme.primaryColor
                                : Color.white.opacity(0.10)
                        )
                        .foregroundStyle(settings.barCount == count ? Color.black : Color.white)
                        .cornerRadius(8)
                    }
                }
            }

            Toggle("Afficher les pics",  isOn: $settings.showPeaks)
                .tint(settings.colorScheme.primaryColor)
            Toggle("Mode miroir",        isOn: $settings.mirrored)
                .tint(settings.colorScheme.primaryColor)
        }
    }
}
