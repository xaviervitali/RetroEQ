import SwiftUI

// MARK: – Public view

struct FrequencyBarsView: View {
    let amplitudes: [CGFloat]
    let peakAmplitudes: [CGFloat]
    let colorScheme: EQColorScheme
    let barCount: Int
    let showPeaks: Bool
    let mirrored: Bool

    var body: some View {
        GeometryReader { geo in
            let spacing: CGFloat = geo.size.width < 400 ? 2 : 3
            let available = geo.size.width - CGFloat(barCount - 1) * spacing
            let barW = max(2, available / CGFloat(barCount))
            let maxH = mirrored
                ? (geo.size.height / 2) - 4
                : geo.size.height - 4

            let bars  = resample(amplitudes,     to: barCount)
            let peaks = resample(peakAmplitudes, to: barCount)

            HStack(alignment: mirrored ? .center : .bottom, spacing: spacing) {
                ForEach(0..<barCount, id: \.self) { i in
                    if mirrored {
                        MirroredBarView(
                            amplitude: bars[i],
                            width: barW,
                            halfMaxH: maxH,
                            gradient: colorScheme.gradient,
                            glowColor: colorScheme.glowColor
                        )
                    } else {
                        SingleBarView(
                            amplitude: bars[i],
                            peak: peaks[i],
                            width: barW,
                            maxH: maxH,
                            gradient: colorScheme.gradient,
                            glowColor: colorScheme.glowColor,
                            showPeak: showPeaks
                        )
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity,
                   alignment: mirrored ? .center : .bottom)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }

    private func resample(_ arr: [CGFloat], to count: Int) -> [CGFloat] {
        guard !arr.isEmpty else { return Array(repeating: 0, count: count) }
        return (0..<count).map { i in
            let srcF = Double(i) / Double(count) * Double(arr.count)
            let lo   = Int(srcF)
            let hi   = min(lo + 1, arr.count - 1)
            let frac = CGFloat(srcF - Double(lo))
            return arr[lo] * (1 - frac) + arr[hi] * frac
        }
    }
}

// MARK: – Single bar (classic, growing from bottom)

private struct SingleBarView: View {
    let amplitude: CGFloat
    let peak: CGFloat
    let width: CGFloat
    let maxH: CGFloat
    let gradient: [Color]
    let glowColor: Color
    let showPeak: Bool

    private var barH: CGFloat { max(3, amplitude * maxH) }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Fixed-height container to anchor peak position
            Color.clear.frame(width: width, height: maxH)

            // Bar body
            RoundedRectangle(cornerRadius: min(width / 3, 4))
                .fill(LinearGradient(
                    colors: gradient,
                    startPoint: .bottom,
                    endPoint: .top
                ))
                .frame(width: width, height: barH)
                .shadow(color: glowColor.opacity(0.85), radius: 5)
                .shadow(color: glowColor.opacity(0.40), radius: 14)

            // Peak dot — offset from bottom by (peak × maxH)
            if showPeak && peak * maxH > barH + 4 {
                Capsule()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: max(width * 0.65, 4), height: 2)
                    .shadow(color: glowColor, radius: 4)
                    .offset(y: -(peak * maxH))
            }
        }
        .animation(.linear(duration: 0.04), value: amplitude)
    }
}

// MARK: – Mirrored bar (grows both up and down from centre)

private struct MirroredBarView: View {
    let amplitude: CGFloat
    let width: CGFloat
    let halfMaxH: CGFloat
    let gradient: [Color]
    let glowColor: Color

    private var barH: CGFloat { max(2, amplitude * halfMaxH) }

    var body: some View {
        VStack(spacing: 1) {
            // Top half — bar grows upward (gradient reversed)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                RoundedRectangle(cornerRadius: min(width / 3, 4))
                    .fill(LinearGradient(
                        colors: gradient.reversed(),
                        startPoint: .bottom,
                        endPoint: .top
                    ))
                    .frame(width: width, height: barH)
                    .shadow(color: glowColor.opacity(0.85), radius: 5)
                    .shadow(color: glowColor.opacity(0.40), radius: 14)
            }
            .frame(height: halfMaxH)

            // Bottom half — bar grows downward
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: min(width / 3, 4))
                    .fill(LinearGradient(
                        colors: gradient,
                        startPoint: .bottom,
                        endPoint: .top
                    ))
                    .frame(width: width, height: barH)
                    .shadow(color: glowColor.opacity(0.85), radius: 5)
                    .shadow(color: glowColor.opacity(0.40), radius: 14)
                Spacer(minLength: 0)
            }
            .frame(height: halfMaxH)
        }
        .animation(.linear(duration: 0.04), value: amplitude)
    }
}
