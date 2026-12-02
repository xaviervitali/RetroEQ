import SwiftUI

// MARK: – Neon wave visualizer

struct NeonWaveView: View {
    /// Mono waveform samples in range –1…1
    let samples: [CGFloat]
    let colorScheme: EQColorScheme

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Layer 1 – wide outer glow
                WaveShape(samples: samples)
                    .stroke(colorScheme.primaryColor, lineWidth: 10)
                    .blur(radius: 28)
                    .opacity(0.35)

                // Layer 2 – mid glow
                WaveShape(samples: samples)
                    .stroke(colorScheme.primaryColor, lineWidth: 5)
                    .blur(radius: 10)
                    .opacity(0.60)

                // Layer 3 – gradient fill under the wave
                WaveFillShape(samples: samples)
                    .fill(LinearGradient(
                        colors: [colorScheme.primaryColor.opacity(0.25), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    ))

                // Layer 4 – sharp, coloured centre line
                WaveShape(samples: samples)
                    .stroke(
                        LinearGradient(
                            colors: colorScheme.gradient,
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                    )

                // Reflection – mirrored copy below, dimmed
                WaveShape(samples: samples.map { -$0 })
                    .stroke(colorScheme.primaryColor, lineWidth: 1)
                    .blur(radius: 4)
                    .opacity(0.25)
            }
        }
    }
}

// MARK: – Smooth bezier wave path

private struct WaveShape: Shape {
    var samples: [CGFloat]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard samples.count > 1 else { return path }

        let midY  = rect.midY
        let ampY  = rect.height * 0.40
        let stepX = rect.width / CGFloat(samples.count - 1)

        path.move(to: CGPoint(x: 0, y: midY - samples[0] * ampY))

        for i in 1..<samples.count {
            let x    = CGFloat(i) * stepX
            let y    = midY - samples[i] * ampY
            let px   = CGFloat(i - 1) * stepX
            let py   = midY - samples[i - 1] * ampY
            let cp1  = CGPoint(x: px + stepX * 0.5, y: py)
            let cp2  = CGPoint(x: x  - stepX * 0.5, y: y)
            path.addCurve(to: CGPoint(x: x, y: y), control1: cp1, control2: cp2)
        }

        return path
    }
}

// MARK: – Closed fill shape (wave + baseline)

private struct WaveFillShape: Shape {
    var samples: [CGFloat]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard samples.count > 1 else { return path }

        let midY  = rect.midY
        let ampY  = rect.height * 0.40
        let stepX = rect.width / CGFloat(samples.count - 1)

        path.move(to: CGPoint(x: 0, y: midY))
        path.addLine(to: CGPoint(x: 0, y: midY - samples[0] * ampY))

        for i in 1..<samples.count {
            let x   = CGFloat(i) * stepX
            let y   = midY - samples[i] * ampY
            let px  = CGFloat(i - 1) * stepX
            let py  = midY - samples[i - 1] * ampY
            let cp1 = CGPoint(x: px + stepX * 0.5, y: py)
            let cp2 = CGPoint(x: x  - stepX * 0.5, y: y)
            path.addCurve(to: CGPoint(x: x, y: y), control1: cp1, control2: cp2)
        }

        path.addLine(to: CGPoint(x: rect.width, y: midY))
        path.closeSubpath()
        return path
    }
}
