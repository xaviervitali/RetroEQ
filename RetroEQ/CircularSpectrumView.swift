import SwiftUI

// MARK: – Circular / radial spectrum visualizer

struct CircularSpectrumView: View {
    let amplitudes: [CGFloat]
    let colorScheme: EQColorScheme

    var body: some View {
        GeometryReader { geo in
            let size   = geo.size
            let maxR   = min(size.width, size.height) * 0.46
            let innerR = maxR * 0.24

            ZStack {
                // Bars drawn via Canvas for performance
                Canvas { ctx, sz in
                    let centre = CGPoint(x: sz.width / 2, y: sz.height / 2)
                    let count  = amplitudes.count
                    let step   = 2.0 * CGFloat.pi / CGFloat(count)

                    for i in 0..<count {
                        let angle  = CGFloat(i) * step - CGFloat.pi / 2
                        let amp    = amplitudes[i]
                        let barLen = amp * (maxR - innerR)
                        let hue    = Double(i) / Double(count)

                        let sx = centre.x + innerR * cos(angle)
                        let sy = centre.y + innerR * sin(angle)
                        let ex = centre.x + (innerR + barLen) * cos(angle)
                        let ey = centre.y + (innerR + barLen) * sin(angle)

                        var bar = Path()
                        bar.move(to: CGPoint(x: sx, y: sy))
                        bar.addLine(to: CGPoint(x: ex, y: ey))

                        let barColor = Color(hue: hue, saturation: 0.9, brightness: 0.75 + Double(amp) * 0.25)

                        // Glow pass
                        ctx.stroke(bar,
                                   with: .color(barColor.opacity(0.30)),
                                   style: StrokeStyle(lineWidth: 9,  lineCap: .round))
                        // Sharp pass
                        ctx.stroke(bar,
                                   with: .color(barColor),
                                   style: StrokeStyle(lineWidth: 3,  lineCap: .round))
                    }
                }

                // Centre circle overlay
                Circle()
                    .fill(colorScheme.primaryColor.opacity(0.07))
                    .frame(width: innerR * 2, height: innerR * 2)
                    .overlay(
                        Circle()
                            .stroke(colorScheme.primaryColor.opacity(0.35), lineWidth: 1.5)
                    )
                    .shadow(color: colorScheme.glowColor.opacity(0.5), radius: 18)
            }
            .frame(width: size.width, height: size.height)
        }
    }
}
