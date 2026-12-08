import SwiftUI

// MARK: – Oscilloscope: CRT screen, graticule and phosphor persistence

struct OscilloscopeView: View {
    /// Last waveforms, oldest first, each –1…1.
    let history: [[CGFloat]]
    let colorScheme: EQColorScheme

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width * 0.86, geo.size.height * 0.86 * 1.33)
            let screen = CGSize(width: side, height: side / 1.33)

            ZStack {
                // Bezel
                RoundedRectangle(cornerRadius: 34)
                    .fill(Color(white: 0.07))
                    .frame(width: screen.width + 56, height: screen.height + 56)
                    .overlay(
                        RoundedRectangle(cornerRadius: 34)
                            .stroke(Color(white: 0.22), lineWidth: 3)
                    )
                    .shadow(color: .black.opacity(0.8), radius: 30)

                Canvas { ctx, size in
                    drawScreen(ctx, size)
                }
                .frame(width: screen.width, height: screen.height)
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .shadow(color: colorScheme.glowColor.opacity(0.35), radius: 24)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func drawScreen(_ ctx: GraphicsContext, _ size: CGSize) {
        let phosphor = colorScheme.primaryColor
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .radialGradient(Gradient(colors: [phosphor.opacity(0.10), .black]),
                                       center: CGPoint(x: size.width / 2, y: size.height / 2),
                                       startRadius: 0, endRadius: size.width * 0.7))

        // Graticule: 10 × 8 divisions, centre axes with ticks
        var grid = Path()
        for i in 1..<10 {
            let x = size.width * CGFloat(i) / 10
            grid.move(to: CGPoint(x: x, y: 0)); grid.addLine(to: CGPoint(x: x, y: size.height))
        }
        for j in 1..<8 {
            let y = size.height * CGFloat(j) / 8
            grid.move(to: CGPoint(x: 0, y: y)); grid.addLine(to: CGPoint(x: size.width, y: y))
        }
        ctx.stroke(grid, with: .color(phosphor.opacity(0.12)), lineWidth: 1)

        var ticks = Path()
        let midX = size.width / 2, midY = size.height / 2
        for k in 0...50 {
            let x = size.width * CGFloat(k) / 50
            ticks.move(to: CGPoint(x: x, y: midY - 5)); ticks.addLine(to: CGPoint(x: x, y: midY + 5))
        }
        for k in 0...40 {
            let y = size.height * CGFloat(k) / 40
            ticks.move(to: CGPoint(x: midX - 5, y: y)); ticks.addLine(to: CGPoint(x: midX + 5, y: y))
        }
        ctx.stroke(ticks, with: .color(phosphor.opacity(0.22)), lineWidth: 1)

        // Traces: older ones fade, like phosphor afterglow
        let count = history.count
        for (age, samples) in history.enumerated() where samples.count > 1 {
            let path = trace(samples, in: size)
            let freshness = CGFloat(age + 1) / CGFloat(count)
            if age == count - 1 {
                ctx.stroke(path, with: .color(phosphor.opacity(0.35)),
                           style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
                ctx.stroke(path, with: .color(phosphor),
                           style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                ctx.stroke(path, with: .color(.white.opacity(0.7)),
                           style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
            } else {
                ctx.stroke(path, with: .color(phosphor.opacity(0.28 * freshness)),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
    }

    private func trace(_ samples: [CGFloat], in size: CGSize) -> Path {
        var path = Path()
        let step = size.width / CGFloat(samples.count - 1)
        let amp = size.height * 0.42
        for (i, v) in samples.enumerated() {
            let p = CGPoint(x: CGFloat(i) * step, y: size.height / 2 - min(1, max(-1, v)) * amp)
            i == 0 ? path.move(to: p) : path.addLine(to: p)
        }
        return path
    }
}
