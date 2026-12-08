import SwiftUI

// MARK: – Crêtes: stacked spectra in perspective, like a mountain range

struct RidgesView: View {
    /// Last spectra, oldest first, each band 0…1.
    let history: [[CGFloat]]
    let colorScheme: EQColorScheme

    /// How many ridges are drawn (every other spectrum of the history).
    private let ridgeCount = 28

    var body: some View {
        Canvas { ctx, size in
            guard !history.isEmpty else { return }
            let step = max(1, history.count / ridgeCount)
            // Oldest first = back row first, so nearer ridges hide farther ones.
            let ridges = stride(from: history.count - 1, through: 0, by: -step)
                .prefix(ridgeCount).reversed().map { history[$0] }

            let horizon = size.height * 0.22
            let front   = size.height * 0.92
            let n = ridges.count

            for (row, spectrum) in ridges.enumerated() {
                // depth 0 = back, 1 = front
                let depth = n > 1 ? CGFloat(row) / CGFloat(n - 1) : 1
                let perspective = 0.35 + 0.65 * depth
                let baseY = horizon + (front - horizon) * depth * depth
                let width = size.width * 0.86 * perspective
                let left  = (size.width - width) / 2
                let lift  = size.height * 0.30 * perspective

                let points = ridgePoints(spectrum, left: left, width: width, baseY: baseY, lift: lift)
                guard let first = points.first, let last = points.last else { continue }

                var fill = Path()
                fill.move(to: CGPoint(x: first.x, y: baseY + 2))
                points.forEach { fill.addLine(to: $0) }
                fill.addLine(to: CGPoint(x: last.x, y: baseY + 2))
                fill.closeSubpath()
                ctx.fill(fill, with: .color(.black))

                var line = Path()
                line.addLines(points)
                let color = depth > 0.97 ? colorScheme.gradient.last ?? .white : colorScheme.primaryColor
                ctx.stroke(line, with: .color(color.opacity(0.25 + 0.75 * depth)),
                           style: StrokeStyle(lineWidth: 1 + 2 * depth, lineJoin: .round))
            }
        }
        .shadow(color: colorScheme.glowColor.opacity(0.45), radius: 10)
    }

    /// Spectrum mirrored around the centre (bass in the middle), with flat shoulders,
    /// so each ridge rises from a flat plain.
    private func ridgePoints(_ spectrum: [CGFloat], left: CGFloat, width: CGFloat,
                             baseY: CGFloat, lift: CGFloat) -> [CGPoint] {
        let half = spectrum.reversed() + spectrum
        let shoulder = 6
        let total = half.count + shoulder * 2
        return (0..<total).map { i in
            let k = i - shoulder
            let v: CGFloat = (0..<half.count).contains(k) ? half[k] : 0
            // Taper towards the edges so the ridge peaks in the centre.
            let t = CGFloat(i) / CGFloat(total - 1)
            let taper = sin(t * .pi)
            return CGPoint(x: left + width * t, y: baseY - v * lift * taper)
        }
    }
}
