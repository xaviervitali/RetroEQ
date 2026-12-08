import SwiftUI

// MARK: – Pulsations: rings leaving the centre on every beat, like a sonar

struct PulseRingsView: View {
    /// Last spectra, oldest first, each band 0…1.
    let history: [[CGFloat]]
    let colorScheme: EQColorScheme

    var body: some View {
        Canvas { ctx, size in
            guard let live = history.last else { return }
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let maxR = hypot(size.width, size.height) / 2
            let count = history.count

            // Each past spectrum is a ring: the older, the wider and fainter.
            // Its thickness and brightness come from that moment's bass.
            for (index, spectrum) in history.enumerated() {
                let age = CGFloat(count - 1 - index) / CGFloat(max(1, AudioAnalyzer.historyLength - 1))
                let bass = Self.bass(spectrum)
                guard bass > 0.25 else { continue }
                let r = 60 + age * maxR
                let ring = Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: 2 * r, height: 2 * r))
                let alpha = (1 - age) * (bass - 0.2) * 1.2
                let color = colorScheme.gradient[index % colorScheme.gradient.count]
                ctx.stroke(ring, with: .color(color.opacity(alpha * 0.35)), lineWidth: 4 + bass * 18)
                ctx.stroke(ring, with: .color(color.opacity(alpha)), lineWidth: 1.5 + bass * 3)
            }

            // Core: a disc that breathes with the bass, ringed by the treble spectrum
            let bass = Self.bass(live)
            let coreR = 50 + bass * 70
            let core = Path(ellipseIn: CGRect(x: centre.x - coreR, y: centre.y - coreR,
                                               width: 2 * coreR, height: 2 * coreR))
            ctx.fill(core, with: .radialGradient(
                Gradient(colors: [.white.opacity(0.9), colorScheme.primaryColor, colorScheme.primaryColor.opacity(0)]),
                center: centre, startRadius: 0, endRadius: coreR))

            var crown = Path()
            let n = live.count
            for i in 0...n {
                let v = live[i % n]
                let angle = CGFloat(i) / CGFloat(n) * 2 * .pi - .pi / 2
                let r = coreR + 12 + v * 60
                let p = CGPoint(x: centre.x + cos(angle) * r, y: centre.y + sin(angle) * r)
                i == 0 ? crown.move(to: p) : crown.addLine(to: p)
            }
            ctx.stroke(crown, with: .color(colorScheme.glowColor.opacity(0.4)), lineWidth: 7)
            ctx.stroke(crown, with: .color(colorScheme.gradient.last ?? .white), lineWidth: 2)
        }
    }

    /// Mean of the lowest bands (≈ 40–150 Hz), 0…1.
    private static func bass(_ spectrum: [CGFloat]) -> CGFloat {
        let low = spectrum.prefix(6)
        return low.isEmpty ? 0 : low.reduce(0, +) / CGFloat(low.count)
    }
}
