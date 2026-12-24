import CoreGraphics
import UIKit

/// A still life drawn by the app, for trying a tool when no photo is at hand.
nonisolated enum Sample {
    static func picture() -> CGImage? {
        let s = CGSize(width: 1200, height: 1500), floor = 1190.0
        guard let back = StudioSet.all.first(where: { $0.name == "Window light" })?.draw(size: s, maxSide: 1500) else { return nil }
        return ContentDrawing.renderer(s).image { g in
            let c = g.cgContext
            UIImage(cgImage: back).draw(in: CGRect(origin: .zero, size: s))
            func gradient(_ stops: [(Double, String)], _ clip: UIBezierPath, from: CGPoint, to: CGPoint) {
                c.saveGState(); clip.addClip()
                c.drawLinearGradient(CGGradient(colorsSpace: ImageKit.sRGB, colors: stops.map { (RGBA(hex: $0.1) ?? .black).cgColor } as CFArray, locations: stops.map { CGFloat($0.0) })!, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                c.restoreGState()
            }
            /// A shadow lies flat on the table, dark where things touch it.
            func shadow(_ x: Double, _ y: Double, _ w: Double) {
                c.saveGState(); c.translateBy(x: x, y: y); c.scaleBy(x: 1, y: 0.2)
                for (r, a) in [(w * 0.95, 0.16), (w * 0.62, 0.38)] {
                    c.drawRadialGradient(CGGradient(colorsSpace: ImageKit.sRGB, colors: [CGColor(srgbRed: 0.16, green: 0.09, blue: 0.05, alpha: a), CGColor(srgbRed: 0.16, green: 0.09, blue: 0.05, alpha: 0)] as CFArray, locations: [0.35, 1])!, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: r, options: [])
                }
                c.restoreGState()
            }
            shadow(560, floor - 4, 330); shadow(842, floor + 34, 180)
            // The bottle.
            let glass = [(0, "3B1A0B"), (0.09, "8A4A1C"), (0.2, "F1B974"), (0.29, "C9792F"), (0.62, "A85D22"), (0.86, "6B3413"), (1, "2E1408")]
            let neck = UIBezierPath(rect: CGRect(x: 502, y: 590, width: 116, height: 96)), body = UIBezierPath(roundedRect: CGRect(x: 390, y: 660, width: 340, height: floor - 660), cornerRadius: 62)
            gradient(glass, neck, from: CGPoint(x: 502, y: 0), to: CGPoint(x: 618, y: 0))
            gradient(glass, body, from: CGPoint(x: 390, y: 0), to: CGPoint(x: 730, y: 0))
            let cap = UIBezierPath(roundedRect: CGRect(x: 484, y: 440, width: 152, height: 162), cornerRadius: 18)
            gradient([(0, "15161A"), (0.18, "6C707A"), (0.3, "35373E"), (0.75, "22242A"), (1, "0C0D10")], cap, from: CGPoint(x: 484, y: 0), to: CGPoint(x: 636, y: 0))
            // Its label.
            let label = CGRect(x: 390, y: 800, width: 340, height: 250)
            gradient([(0, "B9AB97"), (0.16, "FBF4E8"), (0.6, "F3EADB"), (1, "A89A86")], UIBezierPath(rect: label), from: CGPoint(x: 390, y: 0), to: CGPoint(x: 730, y: 0))
            func line(_ t: String, _ size: Double, _ y: Double, _ font: String, _ kern: Double) {
                let a = NSAttributedString(string: t, attributes: [.font: UIFont(name: font, size: size) ?? .systemFont(ofSize: size), .kern: kern, .foregroundColor: UIColor(red: 0.27, green: 0.17, blue: 0.1, alpha: 1)]), w = a.size()
                a.draw(at: CGPoint(x: 560 - (w.width - kern) / 2, y: y))
            }
            line("SAMPLE", 46, 856, "Georgia-Bold", 9); line("orange & cedar", 27, 926, "Georgia-Italic", 1)
            c.setFillColor(CGColor(srgbRed: 0.85, green: 0.45, blue: 0.16, alpha: 1)); c.fillEllipse(in: CGRect(x: 549, y: 984, width: 22, height: 22))
            // An orange next to it.
            let o = CGPoint(x: 842, y: floor - 62), r = 100.0
            c.saveGState(); UIBezierPath(arcCenter: o, radius: r, startAngle: 0, endAngle: 2 * .pi, clockwise: true).addClip()
            c.drawRadialGradient(CGGradient(colorsSpace: ImageKit.sRGB, colors: ["FFC46B", "F58A1F", "C9560C", "7E2F06"].map { RGBA(hex: $0)!.cgColor } as CFArray, locations: [0, 0.38, 0.78, 1])!, startCenter: CGPoint(x: o.x - 34, y: o.y - 40), startRadius: 0, endCenter: o, endRadius: r * 1.05, options: [.drawsAfterEndLocation])
            var seed: UInt64 = 5
            func random() -> Double { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return Double(seed % 10000) / 10000 }
            for _ in 0..<420 { let a = random() * 2 * .pi, d = random().squareRoot() * r; c.setFillColor(CGColor(srgbRed: 0.45, green: 0.18, blue: 0.02, alpha: 0.13)); c.fillEllipse(in: CGRect(x: o.x + cos(a) * d, y: o.y + sin(a) * d, width: 4, height: 4)) }
            c.restoreGState()
            c.setFillColor(CGColor(srgbRed: 0.24, green: 0.36, blue: 0.12, alpha: 1)); c.fillEllipse(in: CGRect(x: o.x - 11, y: o.y - r + 8, width: 24, height: 13))
        }.cgImage
    }
}
