import SwiftUI

// MARK: – VU Meter (two-channel horizontal segments)

struct VUMeterView: View {
    let amplitudes: [CGFloat]
    let colorScheme: EQColorScheme

    private var leftLevel: CGFloat {
        let n = amplitudes.count / 2
        guard n > 0 else { return 0 }
        return amplitudes.prefix(n).reduce(0, +) / CGFloat(n)
    }

    private var rightLevel: CGFloat {
        let n = amplitudes.count / 2
        guard n > 0 else { return 0 }
        return amplitudes.suffix(n).reduce(0, +) / CGFloat(n)
    }

    var body: some View {
        VStack(spacing: 24) {
            VUChannelView(level: leftLevel,  label: "L")
            VUChannelView(level: rightLevel, label: "R")
        }
        .padding(.horizontal, 60)
        .padding(.vertical, 40)
    }
}

// MARK: – Single channel

private struct VUChannelView: View {
    let level: CGFloat
    let label: String

    private let segmentCount = 28

    var body: some View {
        HStack(spacing: 18) {
            // Channel label
            Text(label)
                .font(.system(size: 32, weight: .black, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
                .frame(width: 34)

            VStack(alignment: .leading, spacing: 8) {

                // Segment row
                HStack(spacing: 3) {
                    ForEach(0..<segmentCount, id: \.self) { i in
                        let threshold = CGFloat(i) / CGFloat(segmentCount)
                        let isLit = level >= threshold

                        RoundedRectangle(cornerRadius: 2)
                            .fill(segmentColor(i, isLit: isLit))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .aspectRatio(0.45, contentMode: .fit)
                            .shadow(
                                color: isLit ? segmentColor(i, isLit: true).opacity(0.7) : .clear,
                                radius: 5
                            )
                    }
                }
                .frame(height: 52)
                .animation(.linear(duration: 0.035), value: level)

                // Scale labels
                HStack {
                    Text("–∞")
                    Spacer()
                    Text("–20")
                    Spacer()
                    Text("–10")
                    Spacer()
                    Text("–6")
                    Spacer()
                    Text("–3")
                    Spacer()
                    Text("0 dB")
                    Spacer()
                    Text("+3")
                }
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(.white.opacity(0.25))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.white.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(.white.opacity(0.09), lineWidth: 1)
                )
        )
    }

    private func segmentColor(_ index: Int, isLit: Bool) -> Color {
        guard isLit else { return Color(white: 0.12) }
        let t = CGFloat(index) / CGFloat(segmentCount)
        switch t {
        case ..<0.60: return Color(red: 0.12, green: 0.95, blue: 0.12)  // green
        case ..<0.82: return Color(red: 1.00, green: 0.85, blue: 0.00)  // yellow
        default:      return Color(red: 1.00, green: 0.12, blue: 0.10)  // red
        }
    }
}
