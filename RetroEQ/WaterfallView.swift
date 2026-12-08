import SwiftUI

// MARK: – Cascade: scrolling spectrogram (frequency across, time falling down)

struct WaterfallView: View {
    /// Last spectra, oldest first, each band 0…1.
    let history: [[CGFloat]]
    let colorScheme: EQColorScheme

    var body: some View {
        Canvas { ctx, size in
            let rows = AudioAnalyzer.historyLength
            guard let bands = history.last?.count, bands > 0 else { return }

            let margin = size.width * 0.06
            let area = CGRect(x: margin, y: size.height * 0.1,
                              width: size.width - margin * 2, height: size.height * 0.78)
            let cellW = area.width / CGFloat(bands)
            let cellH = area.height / CGFloat(rows)

            // Opaque screen, so the backdrop (sun, grid) never shows between columns.
            ctx.fill(Path(area), with: .color(colorScheme.rampColor(0)))

            // Newest spectrum on top, older ones flow down and dim.
            for (age, spectrum) in history.reversed().enumerated() {
                let y = area.minY + CGFloat(age) * cellH
                let fade = 1 - CGFloat(age) / CGFloat(rows) * 0.55
                for (b, v) in spectrum.enumerated() {
                    let rect = CGRect(x: area.minX + CGFloat(b) * cellW + 1, y: y,
                                      width: cellW - 2, height: cellH + 0.5)
                    ctx.fill(Path(rect), with: .color(colorScheme.rampColor(v * fade)))
                }
            }

            // Live spectrum line riding on top, with glow
            if let live = history.last {
                var line = Path()
                for (b, v) in live.enumerated() {
                    let p = CGPoint(x: area.minX + (CGFloat(b) + 0.5) * cellW,
                                    y: area.minY - 6 - v * area.height * 0.08)
                    b == 0 ? line.move(to: p) : line.addLine(to: p)
                }
                ctx.stroke(line, with: .color(colorScheme.glowColor.opacity(0.4)), lineWidth: 8)
                ctx.stroke(line, with: .color(colorScheme.primaryColor), lineWidth: 2.5)
            }

            // Frame
            ctx.stroke(Path(roundedRect: area.insetBy(dx: -4, dy: -4), cornerRadius: 6),
                       with: .color(colorScheme.primaryColor.opacity(0.6)), lineWidth: 2)
        }
        .shadow(color: colorScheme.glowColor.opacity(0.3), radius: 16)
    }
}
