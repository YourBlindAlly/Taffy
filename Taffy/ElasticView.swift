import SwiftUI

struct ElasticView: View {
    @ObservedObject var conductor: Conductor

    private static let hues: [Double] = [0.12, 0.45, 0.58, 0.75, 0.0, 0.9, 0.3, 0.65]

    var body: some View {
        Canvas { context, size in
            let barTop = Double(Conductor.edgeTop)
            let barBottom = Double(size.height - Conductor.edgeBottom)
            if barBottom > barTop + 50 {
                let track = Path(roundedRect: CGRect(x: 14, y: barTop, width: 6, height: barBottom - barTop), cornerRadius: 3)
                context.fill(track, with: .color(Color.white.opacity(0.14)))
                let level = conductor.octaveManual
                if level > 0.01 {
                    let h = (barBottom - barTop) * level
                    let fill = Path(roundedRect: CGRect(x: 14, y: barBottom - h, width: 6, height: h), cornerRadius: 3)
                    context.fill(fill, with: .color(Color.white.opacity(0.7)))
                }
            }
            let viz = conductor.viz
            guard viz.active else { return }

            let cx = Double(viz.center.x), cy = Double(viz.center.y)
            let dx = Double(viz.finger.x) - cx, dy = Double(viz.finger.y) - cy
            let dist = hypot(dx, dy)
            let phi = atan2(dy, dx)
            let ux = cos(phi), uy = sin(phi)
            let r0 = 34.0
            let stretch = max(0, dist - r0)
            let pinch = min(0.6, dist / 380.0)

            var path = Path()
            let n = 72
            for i in 0...n {
                let th = Double(i) / Double(n) * 2 * Double.pi
                let w = pow(max(0, cos(th - phi)), 3)
                let px = r0 * cos(th), py = r0 * sin(th)
                let along = px * ux + py * uy
                let perp = -px * uy + py * ux
                let along2 = along + stretch * w
                let perp2 = perp * (1 - pinch * w)
                let x = cx + along2 * ux - perp2 * uy
                let y = cy + along2 * uy + perp2 * ux
                if i == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
            path.closeSubpath()

            let hue = ElasticView.hues[viz.sector % 8]
            let bright = 0.6 + 0.4 * viz.tension
            let color = Color(hue: hue, saturation: 0.7, brightness: bright)
            context.fill(path, with: .color(color.opacity(0.35)))
            context.stroke(path, with: .color(color), lineWidth: 3)

            let dot = Path(ellipseIn: CGRect(x: cx - 6, y: cy - 6, width: 12, height: 12))
            context.fill(dot, with: .color(color.opacity(0.8)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
