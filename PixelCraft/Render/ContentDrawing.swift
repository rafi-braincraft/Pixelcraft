import CoreGraphics
import Foundation
import UIKit

/// Draws text, shapes, stickers and icons into bitmaps. All functions are safe off the main
/// thread (UIGraphicsImageRenderer and NSAttributedString drawing are thread-safe).
nonisolated enum ContentDrawing {
    static func renderer(_ size: CGSize) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: max(size.width.rounded(), 1), height: max(size.height.rounded(), 1)),
                                       format: format)
    }

    // MARK: Text

    static func font(_ spec: TextSpec, size: Double) -> UIFont {
        UIFont(name: spec.fontName, size: size) ?? .systemFont(ofSize: size, weight: .bold)
    }

    static func attributed(_ spec: TextSpec, scale: Double, color: UIColor? = nil) -> NSAttributedString {
        let para = NSMutableParagraphStyle()
        para.alignment = spec.alignment.ns
        para.lineSpacing = spec.lineSpacing * spec.fontSize * scale
        let f = font(spec, size: spec.fontSize * scale)
        let text = spec.allCaps ? spec.text.uppercased() : spec.text
        return NSAttributedString(string: text.isEmpty ? " " : text, attributes: [
            .font: f, .paragraphStyle: para, .foregroundColor: color ?? spec.color.uiColor,
            .kern: spec.letterSpacing * spec.fontSize * scale,
        ])
    }

    /// Natural size of the text box in canvas pixels, including room for stroke, glow and pill.
    static func measure(_ spec: TextSpec) -> CGSize {
        let s = attributed(spec, scale: 1)
        let r = s.boundingRect(with: CGSize(width: 100_000, height: 100_000), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        let pad = padding(spec)
        return CGSize(width: ceil(r.width) + pad * 2, height: ceil(r.height) + pad * 2)
    }

    static func padding(_ spec: TextSpec) -> Double {
        var p = spec.fontSize * 0.12
        if spec.strokeColor != nil { p += spec.fontSize * spec.strokeWidth }
        if spec.glow != nil { p += spec.fontSize * 0.25 }
        if spec.background != nil { p += spec.fontSize * 0.3 }
        return p
    }

    static func text(_ spec: TextSpec, size px: CGSize, scale: Double) -> CGImage? {
        let pad = padding(spec) * scale
        // Room to spare: letters don't shrink quite evenly, and a line that misses the box by a hair would break or be left out altogether.
        let extra = spec.fontSize * scale * 0.1, before = switch spec.alignment { case .left: 0.0; case .center: extra; case .right: extra * 2 }
        let inner = CGRect(x: pad - before, y: pad, width: px.width - pad * 2 + extra * 2, height: px.height - pad * 2 + spec.fontSize * scale * 2)
        let img = renderer(px).image { ctx in
            let cg = ctx.cgContext
            if let bg = spec.background {
                let r = CGRect(origin: .zero, size: px).insetBy(dx: spec.fontSize * scale * 0.08, dy: spec.fontSize * scale * 0.08)
                cg.setFillColor(bg.cgColor)
                cg.addPath(UIBezierPath(roundedRect: r, cornerRadius: min(r.height / 2, spec.fontSize * scale * 0.5)).cgPath)
                cg.fillPath()
            }
            let base = attributed(spec, scale: scale)
            if let stroke = spec.strokeColor {
                // Outline behind the fill, so it doesn't eat into the letters.
                let m = NSMutableAttributedString(attributedString: base)
                m.addAttributes([.strokeColor: stroke.uiColor, .strokeWidth: spec.strokeWidth * 200,
                                 .foregroundColor: stroke.uiColor], range: NSRange(location: 0, length: m.length))
                cg.saveGState()
                m.draw(with: inner, options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                cg.restoreGState()
            }
            if let glow = spec.glow {
                cg.setShadow(offset: .zero, blur: spec.fontSize * scale * 0.35, color: glow.cgColor)
            }
            if let gradient = spec.gradient {
                // Draw the text as a mask, then fill the gradient through it.
                let maskImg = renderer(px).image { c in
                    UIColor.black.setFill()
                    c.fill(CGRect(origin: .zero, size: px))
                    attributed(spec, scale: scale, color: .white).draw(with: inner, options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                }
                if let rgb = maskImg.cgImage, let mask = grayscale(rgb) {
                    if spec.glow != nil {
                        base.draw(with: inner, options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                    }
                    cg.saveGState()
                    cg.setShadow(offset: .zero, blur: 0, color: nil)
                    cg.translateBy(x: 0, y: px.height)
                    cg.scaleBy(x: 1, y: -1)
                    cg.clip(to: CGRect(origin: .zero, size: px), mask: mask)
                    cg.translateBy(x: 0, y: px.height)
                    cg.scaleBy(x: 1, y: -1)
                    drawGradient(gradient, in: CGRect(origin: .zero, size: px), cg)
                    cg.restoreGState()
                }
            } else {
                base.draw(with: inner, options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            }
        }
        return img.cgImage
    }

    /// DeviceGray copy without alpha, as CGContext.clip(to:mask:) requires.
    static func grayscale(_ image: CGImage) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return ctx.makeImage()
    }

    // MARK: Fills

    static func drawGradient(_ g: GradientFill, in rect: CGRect, _ cg: CGContext) {
        let colors = g.colors.map(\.cgColor) as CFArray
        guard let grad = CGGradient(colorsSpace: ImageKit.sRGB, colors: colors, locations: nil) else { return }
        let rad = g.angle * .pi / 180
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let half = (abs(cos(rad)) * rect.width + abs(sin(rad)) * rect.height) / 2
        let d = CGPoint(x: cos(rad) * half, y: sin(rad) * half)
        cg.drawLinearGradient(grad, start: CGPoint(x: c.x - d.x, y: c.y - d.y), end: CGPoint(x: c.x + d.x, y: c.y + d.y),
                              options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    /// Fills `rect` in a top-left (UIKit) context.
    static func drawFill(_ fill: Fill, in rect: CGRect, _ cg: CGContext) {
        switch fill {
        case .transparent: break
        case .color(let c):
            cg.setFillColor(c.cgColor)
            cg.fill(rect)
        case .gradient(let g): drawGradient(g, in: rect, cg)
        case .image(let id):
            guard let img = AssetStore.load(id) else { return }
            let s = max(rect.width / CGFloat(img.width), rect.height / CGFloat(img.height))
            let w = CGFloat(img.width) * s, h = CGFloat(img.height) * s
            UIImage(cgImage: img).draw(in: CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h))
        }
    }

    // MARK: Shapes

    static func path(_ spec: ShapeSpec, in rect: CGRect) -> UIBezierPath {
        switch spec.kind {
        case .rectangle: return UIBezierPath(rect: rect)
        case .circle: return UIBezierPath(ovalIn: rect)
        case .blob: return blob(points: spec.points, randomness: spec.randomness, seed: spec.seed, in: rect)
        case .star:
            let p = UIBezierPath()
            let c = CGPoint(x: rect.midX, y: rect.midY)
            let ro = min(rect.width, rect.height) / 2, ri = ro * 0.45
            for i in 0..<10 {
                let a = -Double.pi / 2 + Double(i) * .pi / 5
                let r = i.isMultiple(of: 2) ? ro : ri
                let pt = CGPoint(x: c.x + cos(a) * r * rect.width / (2 * ro), y: c.y + sin(a) * r * rect.height / (2 * ro))
                i == 0 ? p.move(to: pt) : p.addLine(to: pt)
            }
            p.close()
            return p
        case .heart:
            let p = UIBezierPath()
            let w = rect.width, h = rect.height, x = rect.minX, y = rect.minY
            p.move(to: CGPoint(x: x + w * 0.5, y: y + h * 0.95))
            p.addCurve(to: CGPoint(x: x, y: y + h * 0.32), controlPoint1: CGPoint(x: x + w * 0.2, y: y + h * 0.75), controlPoint2: CGPoint(x: x, y: y + h * 0.55))
            p.addCurve(to: CGPoint(x: x + w * 0.5, y: y + h * 0.18), controlPoint1: CGPoint(x: x, y: y + h * 0.02), controlPoint2: CGPoint(x: x + w * 0.4, y: y))
            p.addCurve(to: CGPoint(x: x + w, y: y + h * 0.32), controlPoint1: CGPoint(x: x + w * 0.6, y: y), controlPoint2: CGPoint(x: x + w, y: y + h * 0.02))
            p.addCurve(to: CGPoint(x: x + w * 0.5, y: y + h * 0.95), controlPoint1: CGPoint(x: x + w, y: y + h * 0.55), controlPoint2: CGPoint(x: x + w * 0.8, y: y + h * 0.75))
            p.close()
            return p
        }
    }

    /// Smooth organic blob through `points` jittered points (Catmull-Rom to Bezier).
    static func blob(points n: Int, randomness: Double, seed: Int, in rect: CGRect) -> UIBezierPath {
        var rng = SeededRandom(seed: UInt64(max(seed, 1)))
        let count = max(n, 3)
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var pts: [CGPoint] = []
        for i in 0..<count {
            let a = Double(i) / Double(count) * 2 * .pi
            let r = 1 - randomness * 0.45 * rng.next()
            pts.append(CGPoint(x: c.x + cos(a) * r * rect.width / 2, y: c.y + sin(a) * r * rect.height / 2))
        }
        let p = UIBezierPath()
        p.move(to: pts[0])
        for i in 0..<count {
            let p0 = pts[(i - 1 + count) % count], p1 = pts[i], p2 = pts[(i + 1) % count], p3 = pts[(i + 2) % count]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            p.addCurve(to: p2, controlPoint1: c1, controlPoint2: c2)
        }
        p.close()
        return p
    }

    static func shape(_ spec: ShapeSpec, size px: CGSize) -> CGImage? {
        renderer(px).image { ctx in
            let rect = CGRect(origin: .zero, size: px)
            path(spec, in: rect).addClip()
            drawFill(spec.fill, in: rect, ctx.cgContext)
        }.cgImage
    }

    static func sticker(_ emoji: String, size px: CGSize) -> CGImage? {
        let side = min(px.width, px.height)
        return renderer(px).image { _ in
            let f = UIFont.systemFont(ofSize: side * 0.82)
            let s = NSAttributedString(string: emoji, attributes: [.font: f])
            let r = s.boundingRect(with: px, options: [.usesLineFragmentOrigin], context: nil)
            s.draw(at: CGPoint(x: (px.width - r.width) / 2, y: (px.height - r.height) / 2))
        }.cgImage
    }

    static func symbol(_ name: String, color: RGBA, size px: CGSize) -> CGImage? {
        let cfg = UIImage.SymbolConfiguration(pointSize: min(px.width, px.height) * 0.8, weight: .regular)
        guard let sym = UIImage(systemName: name, withConfiguration: cfg)?.withTintColor(color.uiColor, renderingMode: .alwaysOriginal)
        else { return nil }
        return renderer(px).image { _ in
            let s = min(px.width / sym.size.width, px.height / sym.size.height)
            let w = sym.size.width * s, h = sym.size.height * s
            sym.draw(in: CGRect(x: (px.width - w) / 2, y: (px.height - h) / 2, width: w, height: h))
        }.cgImage
    }

    /// Draws `image` aspect-fit (or aspect-fill) into a new bitmap of `px`.
    static func placed(_ image: CGImage, size px: CGSize, fill: Bool) -> CGImage? {
        guard let ctx = ImageKit.context(width: Int(px.width.rounded()), height: Int(px.height.rounded())) else { return nil }
        ctx.interpolationQuality = .high
        let sx = px.width / CGFloat(image.width), sy = px.height / CGFloat(image.height)
        let s = fill ? max(sx, sy) : min(sx, sy)
        let w = CGFloat(image.width) * s, h = CGFloat(image.height) * s
        ctx.draw(image, in: CGRect(x: (px.width - w) / 2, y: (px.height - h) / 2, width: w, height: h))
        return ctx.makeImage()
    }
}

nonisolated struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 | 1 }
    /// 0...1
    mutating func next() -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Double(state % 1_000_000) / 1_000_000
    }
}
