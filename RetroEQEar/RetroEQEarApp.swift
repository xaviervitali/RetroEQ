import SwiftUI

@main
struct RetroEQEarApp: App {
    @StateObject private var model = EarModel()

    var body: some Scene {
        WindowGroup {
            EarView(model: model)
                .preferredColorScheme(.dark)
        }
    }
}

struct EarView: View {
    @ObservedObject var model: EarModel

    private let accent = Color(red: 0.85, green: 0.1, blue: 1)
    private let cyan   = Color(red: 0, green: 1, blue: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Text("RETRO·EQ EAR")
                    .font(.system(size: 34, weight: .black, design: .monospaced))
                    .foregroundStyle(accent)
                    .shadow(color: accent, radius: 10)
                Text("> L'IPHONE ÉCOUTE, L'APPLE TV DANSE")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
            }

            status

            bars
                .frame(maxWidth: .infinity)
                .frame(height: 220)

            if let track = model.track {
                VStack(alignment: .leading, spacing: 4) {
                    Text("♪ RECONNU PAR SHAZAM")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                    Text(track.title.uppercased())
                        .font(.system(size: 20, weight: .bold, design: .monospaced))
                        .foregroundStyle(cyan)
                    Text(track.artist.uppercased())
                        .font(.system(size: 15, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .lineLimit(1)
            }

            if let problem = model.problem {
                Text(problem)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.orange)
            }

            Spacer()

            Button(action: model.toggle) {
                Text(model.isRunning ? "■ ARRÊTER" : "▶ DÉMARRER")
                    .font(.system(size: 22, weight: .black, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .foregroundStyle(.black)
                    .background(model.isRunning ? Color.white : accent)
                    .shadow(color: accent.opacity(0.7), radius: 14)
            }

            Text("Posez l'iPhone près des enceintes et laissez l'app ouverte.")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.white.opacity(0.5))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(red: 0.035, green: 0.02, blue: 0.07).ignoresSafeArea())
    }

    private var status: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(model.tvName != nil ? Color.green : (model.isRunning ? Color.orange : Color.gray))
                .frame(width: 10, height: 10)
            Text(statusText)
                .font(.system(size: 15, weight: .medium, design: .monospaced))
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
            let gap: CGFloat = 3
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
