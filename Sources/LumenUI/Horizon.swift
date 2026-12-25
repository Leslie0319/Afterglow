import SwiftUI

extension Color {
    static let amber = Color(red: 1.00, green: 0.71, blue: 0.44)
    static let muted = Color(red: 0.72, green: 0.71, blue: 0.73)
    static let ink = Color(red: 0.085, green: 0.082, blue: 0.099)
}

/// A luminance meter styled as the last light over a rippled horizon.
/// Warm hues belong only to this visualization. The physical LED is white.
struct Horizon: View {
    var level: Double
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let c = CGPoint(x: w * 0.5, y: h * 0.59)
            let a = min(1, max(0, level))
            let r: CGFloat = 27 + a * 6
            var sky = Path()
            sky.addRect(CGRect(origin: .zero, size: size))
            context.fill(sky, with: .linearGradient(Gradient(colors: [
                Color(red: 0.091, green: 0.085, blue: 0.136),
                Color(red: 0.23, green: 0.16, blue: 0.21),
                Color(red: 0.105, green: 0.093, blue: 0.12)
            ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            let orange = Color(red: 1, green: 0.36, blue: 0.12)
            let glow = Gradient(stops: [
                .init(color: .amber.opacity(0.45 + 0.55*a), location: 0),
                .init(color: orange.opacity(0.10 + 0.67*a), location: 0.22),
                .init(color: Color.pink.opacity(0.03 + 0.16*a), location: 0.57),
                .init(color: .clear, location: 1)
            ])
            context.fill(sky, with: .radialGradient(glow, center: c, startRadius: 2, endRadius: w * 0.47))
            for i in 1...69 {
                let x = (1 + sin(Double(i) * 9994.42)) * 0.5 * w
                let y = (1 + cos(Double(i) * 26.64)) * 0.47 * c.y
                let s = i.isMultiple(of: 9) ? 1.4 : 0.8
                let opacity = (0.12 + Double(i % 5) * 0.08) * max(0, 1 - y / c.y)
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: s, height: s)), with: .color(.white.opacity(opacity)))
            }
            for radius in [r + 10, r + 23, r + 39] {
                let arc = Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius*2, height: radius*2))
                context.stroke(arc, with: .color(.amber.opacity(0.06 + 0.14*a)), lineWidth: 0.6)
            }
            let orb = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r - 3, width: r*2, height: r*2))
            context.fill(orb, with: .linearGradient(Gradient(colors: [
                .white.opacity(0.09 + 0.91*a), .amber.opacity(0.04 + 0.96*a)
            ]), startPoint: CGPoint(x:c.x, y:c.y-r), endPoint: c))
            let sea = Path(CGRect(x: 0, y: c.y, width: w, height: h - c.y))
            context.fill(sea, with: .linearGradient(Gradient(colors: [
                Color(red: 0.26, green: 0.15, blue: 0.19), .ink
            ]), startPoint: c, endPoint: CGPoint(x: c.x, y: h)))
            for i in 0..<42 {
                let f = Double(i) / 42
                let y = c.y + (h - c.y) * pow(f, 1.38)
                let shift = (6 + 16 * f) * sin(Double(i) * 31.9) + 5 * cos(Double(i) * 8.72)
                let mid = CGPoint(x: c.x + shift, y: y)
                let decay = (1 - f) * (0.08 + 0.92 * a)
                let width = (36.0 + sin(Double(i) * 16.21) * 15.0) * (1.3 - f * 0.5)
                var path = Path()
                path.move(to: CGPoint(x:0,y:y))
                path.addLine(to: CGPoint(x:w,y:y))
                context.stroke(path, with: .linearGradient(Gradient(colors: [
                    .clear, orange.opacity(0.48*decay), .amber.opacity(decay),
                    Color.white.opacity(decay), .amber.opacity(decay), orange.opacity(0.48*decay), .clear
                ]), startPoint: CGPoint(x:mid.x-2.6*width,y:y),
                    endPoint: CGPoint(x:mid.x+2.6*width,y:y)), lineWidth: i%4 == 0 ? 1.25 : 0.75)
            }
            let horizon = Path(CGRect(x: 0, y: c.y, width: w, height: 0.8))
            context.fill(horizon, with: .linearGradient(Gradient(colors: [
                .clear, .amber.opacity(0.3+0.5*a), .white, .amber.opacity(0.3+0.5*a), .clear
            ]), startPoint: CGPoint(x:0,y:c.y), endPoint: CGPoint(x:w,y:c.y)))
        }
        .accessibilityHidden(true)
    }
}
