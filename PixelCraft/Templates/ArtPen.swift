import CoreGraphics
import UIKit

/// Draws the sample pictures of the templates with soft, simple shading.
nonisolated struct Pen {
    let c: CGContext
    /// The two colours a picture takes from its template.
    let a: RGBA, b: RGBA

    static let dark = RGBA(hex: "26262C")!, light = RGBA(hex: "F7F4EE")!, gold = RGBA(hex: "D9A94E")!, steel = RGBA(hex: "B9C0CA")!, wood = RGBA(hex: "B47B48")!, green = RGBA(hex: "4F8F5B")!

    func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) -> UIBezierPath { UIBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) }
    func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> UIBezierPath { UIBezierPath(ovalIn: CGRect(x: x, y: y, width: w, height: h)) }
    func disc(_ x: Double, _ y: Double, _ r: Double) -> UIBezierPath { oval(x - r, y - r, r * 2, r * 2) }
    func poly(_ p: [Double]) -> UIBezierPath {
        let b = UIBezierPath()
        for i in stride(from: 0, to: p.count - 1, by: 2) { let q = CGPoint(x: p[i], y: p[i + 1]); if i == 0 { b.move(to: q) } else { b.addLine(to: q) } }
        b.close(); return b
    }
    /// A closed outline through the given points without corners.
    func smooth(_ p: [Double]) -> UIBezierPath {
        let q = stride(from: 0, to: p.count - 1, by: 2).map { CGPoint(x: p[$0], y: p[$0 + 1]) }, n = q.count, b = UIBezierPath()
        b.move(to: q[0])
        for i in 0..<n {
            let p0 = q[(i - 1 + n) % n], p1 = q[i], p2 = q[(i + 1) % n], p3 = q[(i + 2) % n]
            b.addCurve(to: p2, controlPoint1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6), controlPoint2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        b.close(); return b
    }
    func flat(_ p: UIBezierPath, _ color: RGBA, _ alpha: Double = 1) { color.uiColor.withAlphaComponent(color.a * alpha).setFill(); p.fill() }
    func line(_ p: UIBezierPath, _ color: RGBA, _ width: Double) { color.uiColor.setStroke(); p.lineWidth = width; p.lineCapStyle = .round; p.lineJoinStyle = .round; p.stroke() }
    func path(_ f: (UIBezierPath) -> Void) -> UIBezierPath { let p = UIBezierPath(); f(p); return p }
    func run(_ p: UIBezierPath, _ colors: [RGBA], from: CGPoint, to: CGPoint) {
        guard let g = CGGradient(colorsSpace: ImageKit.sRGB, colors: colors.map(\.cgColor) as CFArray, locations: nil) else { return }
        c.saveGState(); p.addClip(); c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); c.restoreGState()
    }
    /// Light from the left on something round, like a bottle.
    func tube(_ p: UIBezierPath, _ color: RGBA) {
        let r = p.bounds
        run(p, [color.mixed(.black, 0.22), color.mixed(.white, 0.28), color, color.mixed(.black, 0.08), color.mixed(.black, 0.34)], from: CGPoint(x: r.minX, y: 0), to: CGPoint(x: r.maxX, y: 0))
    }
    /// Light from above on something flat.
    func top(_ p: UIBezierPath, _ color: RGBA, _ depth: Double = 0.18) {
        let r = p.bounds
        run(p, [color.mixed(.white, depth), color, color.mixed(.black, depth)], from: CGPoint(x: r.minX, y: r.minY), to: CGPoint(x: r.minX + r.width * 0.25, y: r.maxY))
    }
    func ball(_ p: UIBezierPath, _ color: RGBA) {
        let r = p.bounds, at = CGPoint(x: r.minX + r.width * 0.34, y: r.minY + r.height * 0.3), far = max(r.width, r.height)
        guard let g = CGGradient(colorsSpace: ImageKit.sRGB, colors: [color.mixed(.white, 0.45), color, color.mixed(.black, 0.36)].map(\.cgColor) as CFArray, locations: [0, 0.42, 1]) else { return }
        c.saveGState(); p.addClip(); c.drawRadialGradient(g, startCenter: at, startRadius: 0, endCenter: at, endRadius: far * 0.8, options: [.drawsAfterEndLocation]); c.restoreGState()
    }
    func shine(_ p: UIBezierPath, _ alpha: Double = 0.35) { flat(p, .white, alpha) }
    func inside(_ p: UIBezierPath, _ draw: () -> Void) { c.saveGState(); p.addClip(); draw(); c.restoreGState() }
    func turned(_ degrees: Double, _ x: Double, _ y: Double, _ draw: () -> Void) { c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: degrees * .pi / 180); c.translateBy(x: -x, y: -y); draw(); c.restoreGState() }
    func leaf(_ x: Double, _ y: Double, _ long: Double, _ wide: Double, _ degrees: Double, _ color: RGBA) {
        turned(degrees, x, y) {
            let p = path { p in p.move(to: CGPoint(x: x, y: y)); p.addCurve(to: CGPoint(x: x, y: y - long), controlPoint1: CGPoint(x: x - wide, y: y - long * 0.3), controlPoint2: CGPoint(x: x - wide * 0.7, y: y - long * 0.8)); p.addCurve(to: CGPoint(x: x, y: y), controlPoint1: CGPoint(x: x + wide * 0.7, y: y - long * 0.8), controlPoint2: CGPoint(x: x + wide, y: y - long * 0.3)) }
            run(p, [color.mixed(.white, 0.22), color, color.mixed(.black, 0.25)], from: CGPoint(x: x - wide, y: 0), to: CGPoint(x: x + wide, y: 0))
            line(path { $0.move(to: CGPoint(x: x, y: y - long * 0.06)); $0.addLine(to: CGPoint(x: x, y: y - long * 0.9)) }, color.mixed(.white, 0.35), max(long * 0.012, 1.5))
        }
    }
    func bloom(_ x: Double, _ y: Double, _ r: Double, _ color: RGBA, _ petals: Int = 7) {
        for i in 0..<petals { turned(Double(i) * 360 / Double(petals), x, y) { ball(oval(x - r * 0.34, y - r, r * 0.68, r * 0.86), color) } }
        ball(disc(x, y, r * 0.27), RGBA(hex: "F6C445")!)
    }
    func shadow(_ x: Double, _ y: Double, _ w: Double, _ alpha: Double = 0.34) {
        c.saveGState(); c.translateBy(x: x, y: y); c.scaleBy(x: 1, y: 0.16)
        if let g = CGGradient(colorsSpace: ImageKit.sRGB, colors: [CGColor(gray: 0, alpha: alpha), CGColor(gray: 0, alpha: alpha * 0.45), CGColor(gray: 0, alpha: 0)] as CFArray, locations: [0.2, 0.6, 1]) { c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: w, options: []) }
        c.restoreGState()
    }
}
