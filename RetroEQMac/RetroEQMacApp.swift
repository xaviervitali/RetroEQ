import SwiftUI
import AppKit

/// Menu bar app: captures the Mac's sound and drives RetroEQ on the Apple TV.
@main
struct RetroEQMacApp: App {
    @StateObject private var model = MacEarModel()

    var body: some Scene {
        MenuBarExtra {
            MacEarView(model: model)
                .preferredColorScheme(.dark)
        } label: {
            Image(systemName: menuIcon)
        }
        .menuBarExtraStyle(.window)
    }

    private var menuIcon: String {
        if !model.isRunning { return "waveform.slash" }
        return model.tvName != nil ? "waveform.circle.fill" : "waveform"
    }
}

struct MacEarView: View {
    @ObservedObject var model: MacEarModel

    private let accent = Color(red: 0.85, green: 0.1, blue: 1)
    private let cyan   = Color(red: 0, green: 1, blue: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("RETRO·EQ MAC")
                    .font(.system(size: 22, weight: .black, design: .monospaced))
                    .foregroundStyle(accent)
                    .shadow(color: accent, radius: 8)
                Text("> LE MAC JOUE, L'APPLE TV DANSE")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
            }

            status

            bars
                .frame(maxWidth: .infinity)
                .frame(height: 90)

            if let track = model.track {
                VStack(alignment: .leading, spacing: 2) {
                    Text("♪ RECONNU PAR SHAZAM")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                    Text(track.title.uppercased())
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(cyan)
                    Text(track.artist.uppercased())
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .lineLimit(1)
            }

            if model.hearsNothing {
                Text("Aucun son capté. Lancez une musique ; si rien ne bouge, autorisez RetroEQ Mac dans Réglages Système › Confidentialité et sécurité › Enregistrement de l’écran et de l’audio système, section « Enregistrement audio du système uniquement » (pas dans Micro).")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.yellow)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let problem = model.problem {
                Text(problem)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button(model.isRunning ? "■ Arrêter" : "▶ Démarrer", action: model.toggle)
                    .keyboardShortcut(.defaultAction)
                Spacer()
                Button("Quitter") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .font(.system(size: 12, weight: .bold, design: .monospaced))
        }
        .padding(16)
        .frame(width: 300)
        .background(Color(red: 0.035, green: 0.02, blue: 0.07))
    }

    private var status: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(model.tvName != nil ? Color.green : (model.isRunning ? Color.orange : Color.gray))
                .frame(width: 8, height: 8)
            Text(statusText)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.9))
        }
    }

    private var statusText: String {
        if let name = model.tvName { return "Connecté à « \(name) »" }
        return model.isRunning ? "Recherche de l'Apple TV…" : "En pause"
    }

    private var bars: some View {
        Canvas { ctx, size in
            let n = model.bands.count
            let gap: CGFloat = 2
            let w = (size.width - CGFloat(n - 1) * gap) / CGFloat(n)
            for (i, v) in model.bands.enumerated() {
                let h = max(2, CGFloat(v) * size.height)
                let rect = CGRect(x: CGFloat(i) * (w + gap), y: size.height - h, width: w, height: h)
                ctx.fill(Path(rect), with: .linearGradient(
                    Gradient(colors: [accent, cyan]),
                    startPoint: CGPoint(x: 0, y: size.height),
                    endPoint: CGPoint(x: 0, y: 0)))
            }
        }
    }
}
