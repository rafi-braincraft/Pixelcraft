import CoreGraphics
import UIKit

/// The outlines of all shapes. Each fills the rectangle it is given; patterns may reach past it and are cut off by the layer.
nonisolated extension ContentDrawing {
    static func path(_ spec: ShapeSpec, in r: CGRect) -> UIBezierPath {
        let w = r.width, h = r.height, short = min(w, h), n = max(spec.points, 1), c = CGPoint(x: r.midX, y: r.midY)
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * w, y: r.minY + y * h) }
        func polygon(_ p: [(Double, Double)]) -> UIBezierPath {
            let b = UIBezierPath()
            for (i, q) in p.enumerated() { if i == 0 { b.move(to: at(q.0, q.1)) } else { b.addLine(to: at(q.0, q.1)) } }
            b.close(); return b
        }
        /// Corners on two circles in turn, the second one `inner` as large.
        func spikes(_ count: Int, _ inner: Double) -> UIBezierPath {
            polygon((0..<count * 2).map { i in let a = -Double.pi / 2 + Double(i) * .pi / Double(count), q = i.isMultiple(of: 2) ? 0.5 : 0.5 * inner; return (0.5 + cos(a) * q, 0.5 + sin(a) * q) })
        }
        /// A path drawn in a unit box, stretched over the rectangle.
        func stretched(_ b: UIBezierPath) -> UIBezierPath { b.apply(CGAffineTransform(a: w, b: 0, c: 0, d: h, tx: r.minX, ty: r.minY)); return b }

        switch spec.kind {
        case .rectangle: return UIBezierPath(rect: r)
        case .circle: return UIBezierPath(ovalIn: r)
        case .blob: return blob(points: spec.points, randomness: spec.randomness, seed: spec.seed, in: r)
        case .star: return spikes(5, 0.45)
        case .heart:
            let p = UIBezierPath()
            p.move(to: at(0.5, 0.95))
            p.addCurve(to: at(0, 0.32), controlPoint1: at(0.2, 0.75), controlPoint2: at(0, 0.55))
            p.addCurve(to: at(0.5, 0.18), controlPoint1: at(0, 0.02), controlPoint2: at(0.4, 0))
            p.addCurve(to: at(1, 0.32), controlPoint1: at(0.6, 0), controlPoint2: at(1, 0.02))
            p.addCurve(to: at(0.5, 0.95), controlPoint1: at(1, 0.55), controlPoint2: at(0.8, 0.75))
            p.close(); return p
        case .arch:
            let top = min(w / 2 / h, 1), p = UIBezierPath()
            p.move(to: at(0, 1)); p.addLine(to: at(0, top))
            p.addCurve(to: at(0.5, 0), controlPoint1: at(0, top * 0.4477), controlPoint2: at(0.2239, 0))
            p.addCurve(to: at(1, top), controlPoint1: at(0.7761, 0), controlPoint2: at(1, top * 0.4477))
            p.addLine(to: at(1, 1)); p.close(); return p
        case .half:
            let p = UIBezierPath()
            p.move(to: at(0, 1))
            p.addCurve(to: at(0.5, 0), controlPoint1: at(0, 0.4477), controlPoint2: at(0.2239, 0))
            p.addCurve(to: at(1, 1), controlPoint1: at(0.7761, 0), controlPoint2: at(1, 0.4477))
            p.close(); return p
        case .ring:
            let p = UIBezierPath(ovalIn: r), t = max(short * spec.randomness * 0.4, 0.5)
            p.append(UIBezierPath(ovalIn: r.insetBy(dx: t, dy: t))); p.usesEvenOddFillRule = true; return p
        case .triangle: return polygon([(0.5, 0), (1, 1), (0, 1)])
        case .diamond: return polygon([(0.5, 0), (1, 0.5), (0.5, 1), (0, 0.5)])
        case .hexagon: return polygon([(0.25, 0), (0.75, 0), (1, 0.5), (0.75, 1), (0.25, 1), (0, 0.5)])
        case .burst: return spikes(max(n, 5), 1 - spec.randomness * 0.45)
        case .sparkle:
            let p = UIBezierPath(), k = 0.42
            p.move(to: at(0.5, 0))
            for (x, y, cx, cy) in [(1.0, 0.5, 1 - k, k), (0.5, 1, 1 - k, 1 - k), (0, 0.5, k, 1 - k), (0.5, 0, k, k)] { p.addQuadCurve(to: at(x, y), controlPoint: at(cx, cy)) }
            p.close(); return p
        case .wave:
            let p = UIBezierPath(), waves = max(1, min(n / 3, 5)), lift = min(0.16 + spec.randomness * 0.3, 0.5), step = 1 / Double(waves) / 2
            p.move(to: at(0, lift / 2))
            for i in 0..<waves * 2 { let x = Double(i) * step, to = i.isMultiple(of: 2) ? -0.15 : 1.15; p.addCurve(to: at(x + step, lift / 2), controlPoint1: at(x + step * 0.36, lift * to), controlPoint2: at(x + step * 0.64, lift * to)) }
            p.addLine(to: at(1, 1)); p.addLine(to: at(0, 1)); p.close(); return p
        case .bubble:
            let tail = min(h * 0.2, w * 0.2), body = CGRect(x: r.minX, y: r.minY, width: w, height: h - tail), p = UIBezierPath(roundedRect: body, cornerRadius: min(body.width, body.height) * 0.28), x = body.minX + min(body.width, body.height) * 0.3
            let t = UIBezierPath(); t.move(to: CGPoint(x: x, y: body.maxY - tail * 0.3)); t.addLine(to: CGPoint(x: x + tail * 1.6, y: body.maxY - tail * 0.3)); t.addLine(to: CGPoint(x: x, y: r.maxY)); t.close()
            p.append(t); return p
        case .ticket:
            let q = short * 0.13, k = short * 0.07, p = UIBezierPath()
            p.move(to: CGPoint(x: r.minX + k, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX - k, y: r.minY)); p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + k), controlPoint: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.midY - q)); p.addArc(withCenter: CGPoint(x: r.maxX, y: r.midY), radius: q, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - k)); p.addQuadCurve(to: CGPoint(x: r.maxX - k, y: r.maxY), controlPoint: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX + k, y: r.maxY)); p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - k), controlPoint: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.midY + q)); p.addArc(withCenter: CGPoint(x: r.minX, y: r.midY), radius: q, startAngle: .pi / 2, endAngle: -.pi / 2, clockwise: false)
            p.addLine(to: CGPoint(x: r.minX, y: r.minY + k)); p.addQuadCurve(to: CGPoint(x: r.minX + k, y: r.minY), controlPoint: CGPoint(x: r.minX, y: r.minY)); p.close(); return p
        case .ribbon: let d = min(h * 0.4, w * 0.1) / w; return polygon([(0, 0), (1, 0), (1 - d, 0.5), (1, 1), (0, 1), (d, 0.5)])
        case .arrow: let d = min(h * 0.6, w * 0.6) / w; return polygon([(0, 0.32), (1 - d, 0.32), (1 - d, 0), (1, 0.5), (1 - d, 1), (1 - d, 0.68), (0, 0.68)])
        case .plus: return polygon([(0.34, 0), (0.66, 0), (0.66, 0.34), (1, 0.34), (1, 0.66), (0.66, 0.66), (0.66, 1), (0.34, 1), (0.34, 0.66), (0, 0.66), (0, 0.34), (0.34, 0.34)])
        case .moon:
            let p = UIBezierPath()
            p.addArc(withCenter: CGPoint(x: 0.5, y: 0.5), radius: 0.5, startAngle: 0.896, endAngle: 2 * .pi - 0.896, clockwise: true)
            p.addArc(withCenter: CGPoint(x: 0.725, y: 0.5), radius: 0.4, startAngle: 2 * .pi - 1.351, endAngle: 1.351, clockwise: false)
            p.close(); return stretched(p)
        case .leaf:
            let p = UIBezierPath()
            p.move(to: at(0, 1)); p.addCurve(to: at(1, 0), controlPoint1: at(-0.05, 0.35), controlPoint2: at(0.45, 0)); p.addCurve(to: at(0, 1), controlPoint1: at(1, 0.55), controlPoint2: at(0.65, 1.05)); p.close(); return p
        case .flower:
            let p = UIBezierPath(), k = max(n, 4), q = 0.5 / (1 + 1 / sin(.pi / Double(k)) * 0.92), d = 0.5 - q
            for i in 0..<k { let a = -Double.pi / 2 + Double(i) * 2 * .pi / Double(k); p.append(UIBezierPath(arcCenter: CGPoint(x: 0.5 + cos(a) * d, y: 0.5 + sin(a) * d), radius: q, startAngle: 0, endAngle: 2 * .pi, clockwise: true)) }
            p.append(UIBezierPath(arcCenter: CGPoint(x: 0.5, y: 0.5), radius: d, startAngle: 0, endAngle: 2 * .pi, clockwise: true)); return stretched(p)
        case .bolt: return polygon([(0.62, 0), (0.08, 0.58), (0.44, 0.58), (0.34, 1), (0.92, 0.38), (0.54, 0.38)])
        case .brush:
            // A dry brush: long sides that waver a little, ends that fray.
            var dice = SeededRandom(seed: UInt64(max(spec.seed, 1))); var p: [(Double, Double)] = []
            for i in 0...24 { p.append((0.03 + 0.94 * Double(i) / 24, 0.05 + 0.09 * dice.next())) }
            for i in 1..<10 { p.append((i.isMultiple(of: 2) ? 1 - 0.015 * dice.next() : 0.955 + 0.03 * dice.next(), 0.08 + 0.084 * Double(i))) }
            for i in 0...24 { p.append((0.97 - 0.94 * Double(i) / 24, 0.95 - 0.09 * dice.next())) }
            for i in 1..<10 { p.append((i.isMultiple(of: 2) ? 0.015 * dice.next() : 0.045 - 0.03 * dice.next(), 0.92 - 0.084 * Double(i))) }
            return polygon(p)
        case .squiggle:
            let line = CGMutablePath(), bends = max(n, 2), t = h * 0.24, top = r.minY + t / 2, low = r.maxY - t / 2, step = (w - t) / Double(bends)
            line.move(to: CGPoint(x: r.minX + t / 2, y: low))
            for i in 0..<bends { let x = r.minX + t / 2 + Double(i) * step, a = i.isMultiple(of: 2) ? low : top, b = i.isMultiple(of: 2) ? top : low; line.addCurve(to: CGPoint(x: x + step, y: b), control1: CGPoint(x: x + step / 2, y: a), control2: CGPoint(x: x + step / 2, y: b)) }
            return UIBezierPath(cgPath: line.copy(strokingWithWidth: t, lineCap: .round, lineJoin: .round, miterLimit: 1))
        case .rays:
            let p = UIBezierPath(), far = hypot(w, h), k = max(n, 3) * 2
            for i in 0..<k { let a = Double(i) * 2 * .pi / Double(k), b = a + .pi / Double(k); p.move(to: c); p.addLine(to: CGPoint(x: c.x + cos(a) * far, y: c.y + sin(a) * far)); p.addLine(to: CGPoint(x: c.x + cos(b) * far, y: c.y + sin(b) * far)); p.close() }
            return p
        case .stripes:
            let p = UIBezierPath(), step = short / Double(max(n, 2)), count = Int(((w + h) / step).rounded(.up))
            for i in 0...count { let x = r.minX - h + Double(i) * step; p.move(to: CGPoint(x: x, y: r.maxY)); p.addLine(to: CGPoint(x: x + h, y: r.minY)); p.addLine(to: CGPoint(x: x + h + step / 2, y: r.minY)); p.addLine(to: CGPoint(x: x + step / 2, y: r.maxY)); p.close() }
            return p
        case .dots:
            let p = UIBezierPath(), step = short / Double(max(n, 2)), d = step * (0.2 + spec.randomness * 0.6), across = max(Int((w / step).rounded()), 1), down = max(Int((h / step).rounded()), 1)
            for y in 0..<down { for x in 0..<across { p.append(UIBezierPath(ovalIn: CGRect(x: r.minX + (Double(x) + 0.5) * w / Double(across) - d / 2, y: r.minY + (Double(y) + 0.5) * h / Double(down) - d / 2, width: d, height: d))) } }
            return p
        case .checks:
            let p = UIBezierPath(), step = short / Double(max(n, 2)), across = max(Int((w / step).rounded()), 1), down = max(Int((h / step).rounded()), 1), cw = w / Double(across), ch = h / Double(down)
            for y in 0..<down { for x in 0..<across where (x + y).isMultiple(of: 2) { p.append(UIBezierPath(rect: CGRect(x: r.minX + Double(x) * cw, y: r.minY + Double(y) * ch, width: cw, height: ch))) } }
            return p
        case .confetti:
            let p = UIBezierPath(); var dice = SeededRandom(seed: UInt64(max(spec.seed, 1)))
            for i in 0..<n * 6 {
                let s = max(short, (w * h).squareRoot() * 1.5) * (0.012 + 0.018 * dice.next()), x = r.minX + w * dice.next(), y = r.minY + h * dice.next(), turn = dice.next() * .pi
                let piece = i.isMultiple(of: 3) ? UIBezierPath(ovalIn: CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) : UIBezierPath(roundedRect: CGRect(x: -s * 0.9, y: -s * 0.3, width: s * 1.8, height: s * 0.6), cornerRadius: s * 0.12)
                piece.apply(CGAffineTransform(translationX: x, y: y).rotated(by: turn)); p.append(piece)
            }
            return p
        }
    }
}
