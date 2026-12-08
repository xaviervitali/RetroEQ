import SwiftUI
import UIKit

extension EQColorScheme {

    /// 0…1 intensity mapped from black through the scheme's gradient,
    /// for heat-map styles (Cascade). Computed once per scheme.
    func rampColor(_ value: CGFloat) -> Color {
        let ramp = Self.rampCache[self] ?? makeRamp()
        let i = Int((min(1, max(0, value)) * CGFloat(ramp.count - 1)).rounded())
        return ramp[i]
    }

    private static var rampCache: [EQColorScheme: [Color]] = [:]

    private func makeRamp() -> [Color] {
        let stops: [(CGFloat, CGFloat, CGFloat)] =
            [(0.02, 0.0, 0.06)] + gradient.map { color in
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
                return (r, g, b)
            }
        let steps = 48
        let ramp = (0..<steps).map { i -> Color in
            let t = CGFloat(i) / CGFloat(steps - 1) * CGFloat(stops.count - 1)
            let k = min(Int(t), stops.count - 2)
            let f = t - CGFloat(k)
            let (r0, g0, b0) = stops[k], (r1, g1, b1) = stops[k + 1]
            return Color(red: r0 + (r1 - r0) * f, green: g0 + (g1 - g0) * f, blue: b0 + (b1 - b0) * f)
        }
        Self.rampCache[self] = ramp
        return ramp
    }
}
