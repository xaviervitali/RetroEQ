import SwiftUI

// MARK: – Retro backdrop: sky gradient, sun, perspective grid, CRT scanlines

/// 80s synthwave scene drawn behind every visualizer, tinted by the palette.
struct RetroBackdrop: View {
    let colorScheme: EQColorScheme
    /// 0…1, how lively the scene is (drives grid scroll speed and sun glow).
    var energy: CGFloat = 0.3

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                let horizon = geo.size.height * 0.62
                ZStack {
                    sky
                    sun(size: geo.size, horizon: horizon)
                    grid(size: geo.size, horizon: horizon, time: t)
                    horizonGlow(size: geo.size, horizon: horizon)
                }
            }
        }
        .overlay(CRTOverlay())
        .ignoresSafeArea()
    }

    private var sky: some View {
        LinearGradient(
            colors: [
                Color(red: 0.05, green: 0.02, blue: 0.16),
                Color(red: 0.18, green: 0.04, blue: 0.32),
                colorScheme.primaryColor.opacity(0.35),
                Color(red: 0.08, green: 0.01, blue: 0.14),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    private func sun(size: CGSize, horizon: CGFloat) -> some View {
        let d = min(size.width, size.height) * 0.42
        return Circle()
            .fill(LinearGradient(colors: colorScheme.gradient.reversed(),
                                 startPoint: .top, endPoint: .bottom))
            .frame(width: d, height: d)
            .mask(SunStripes())
            .shadow(color: colorScheme.glowColor.opacity(0.4 + energy * 0.4), radius: 40)
            .opacity(0.55)
            .position(x: size.width / 2, y: horizon - d * 0.22)
            .mask(Rectangle().frame(height: horizon).frame(maxHeight: .infinity, alignment: .top))
    }

    private func grid(size: CGSize, horizon: CGFloat, time: Double) -> some View {
        let color = colorScheme.primaryColor
        let speed = 0.25 + Double(energy) * 0.9
        let scroll = CGFloat((time * speed).truncatingRemainder(dividingBy: 1))
        return Canvas { ctx, sz in
            let floorH = sz.height - horizon
            var path = Path()
            // Horizontal lines, spaced closer near the horizon (perspective).
            let rows = 14
            for i in 0..<rows {
                let p = (CGFloat(i) + scroll) / CGFloat(rows)
                let y = horizon + floorH * p * p
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: sz.width, y: y))
            }
            // Vertical lines converging to the vanishing point.
            let cols = 24
            let vx = sz.width / 2
            for i in -cols...cols {
                let xBottom = vx + CGFloat(i) * sz.width / CGFloat(cols) * 1.6
                path.move(to: CGPoint(x: vx + (xBottom - vx) * 0.04, y: horizon))
                path.addLine(to: CGPoint(x: xBottom, y: sz.height))
            }
            ctx.addFilter(.shadow(color: color, radius: 6))
            ctx.stroke(path, with: .color(color.opacity(0.75)), lineWidth: 1.6)
        }
        .mask(LinearGradient(colors: [.clear, .white, .white],
                             startPoint: UnitPoint(x: 0.5, y: horizon / size.height),
                             endPoint: .bottom))
    }

    private func horizonGlow(size: CGSize, horizon: CGFloat) -> some View {
        Rectangle()
            .fill(colorScheme.primaryColor)
            .frame(height: 2)
            .shadow(color: colorScheme.glowColor, radius: 12)
            .shadow(color: colorScheme.glowColor.opacity(0.6), radius: 30)
            .position(x: size.width / 2, y: horizon)
    }
}

/// Horizontal cut-outs at the bottom of the sun, classic synthwave look.
private struct SunStripes: View {
    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            Canvas { ctx, sz in
                ctx.fill(Path(CGRect(origin: .zero, size: sz)), with: .color(.white))
                for i in 0..<6 {
                    let y = h * (0.55 + CGFloat(i) * 0.075)
                    let gap = 2 + CGFloat(i) * 2.2
                    ctx.blendMode = .clear
                    ctx.fill(Path(CGRect(x: 0, y: y, width: sz.width, height: gap)), with: .color(.black))
                }
            }
        }
    }
}

// MARK: – CRT overlay: scanlines + vignette

struct CRTOverlay: View {
    var body: some View {
        ZStack {
            Canvas { ctx, sz in
                var y: CGFloat = 0
                while y < sz.height {
                    ctx.fill(Path(CGRect(x: 0, y: y, width: sz.width, height: 1.5)),
                             with: .color(.black.opacity(0.22)))
                    y += 4
                }
            }
            RadialGradient(colors: [.clear, .black.opacity(0.55)],
                           center: .center, startRadius: 300, endRadius: 1300)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}

// MARK: – Retro typography helpers

extension Font {
    /// Chunky monospaced type, like a hi-fi front panel.
    static func retro(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}
