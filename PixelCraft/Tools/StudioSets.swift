import CoreGraphics
import CoreImage
import UIKit

/// Backdrops drawn by the app itself: paper sweeps, podiums, stone, sky and light. The floor starts about three
/// quarters of the way down, so a product standing at the bottom of the picture looks placed in it.
nonisolated struct StudioSet: Identifiable, Hashable, Sendable {
    enum Kind: Sendable { case sweep, podium, arch, window, leaves, marble, concrete, wood, silk, sky, bokeh, terrazzo, neon, spot, dunes, waves }
    var name: String, kind: Kind, a: RGBA, b: RGBA
    var id: String { name }

    private init(_ name: String, _ kind: Kind, _ a: String, _ b: String) { self.name = name; self.kind = kind; self.a = RGBA(hex: a)!; self.b = RGBA(hex: b)! }
    static let all: [StudioSet] = [
        StudioSet("White studio", .sweep, "F7F7F8", "E4E5E8"), StudioSet("Warm studio", .sweep, "F3E4D3", "DCC3A8"), StudioSet("Blush studio", .sweep, "F9DADF", "EBB4BF"), StudioSet("Sage studio", .sweep, "D9E4D4", "B4C7AE"),
        StudioSet("Sky studio", .sweep, "D3E6F7", "A6C8E8"), StudioSet("Night studio", .sweep, "34363E", "17181C"), StudioSet("Sand podium", .podium, "F0E2CF", "D8BC98"), StudioSet("Pink podium", .podium, "FBD5DC", "EE9FB0"),
        StudioSet("Blue podium", .podium, "CFE0F5", "8FB3E0"), StudioSet("Dark podium", .podium, "3B3D47", "1B1C22"), StudioSet("Mint arch", .arch, "D5EFE3", "93CDB4"), StudioSet("Clay arch", .arch, "F2D3BE", "D4906B"),
        StudioSet("Lilac arch", .arch, "E5DAF7", "B59CE3"), StudioSet("Window light", .window, "F1E3D2", "D7BD9E"), StudioSet("Cool window", .window, "DFE7EF", "B4C3D3"), StudioSet("Leaf shade", .leaves, "F4EADB", "DCC8AC"),
        StudioSet("Garden shade", .leaves, "DCE8D8", "AFC7A7"), StudioSet("White marble", .marble, "F5F5F4", "8C8F96"), StudioSet("Black marble", .marble, "1D1E22", "C9B27C"), StudioSet("Green marble", .marble, "1E4A3D", "9CC9B4"),
        StudioSet("Concrete", .concrete, "BFC1C3", "8F9296"), StudioSet("Plaster", .concrete, "EADFD2", "CDBCA8"), StudioSet("Light wood", .wood, "E2C39A", "B98E5C"), StudioSet("Dark wood", .wood, "6A442B", "3A2415"),
        StudioSet("Cream silk", .silk, "F6EBDD", "CDB394"), StudioSet("Red silk", .silk, "C4283B", "5E0F1C"), StudioSet("Blue sky", .sky, "3F8FE0", "CFE8FB"), StudioSet("Sunset sky", .sky, "4A4E9E", "FFB27D"),
        StudioSet("City lights", .bokeh, "10131F", "FFB74D"), StudioSet("Party lights", .bokeh, "1D0F2E", "FF5FC4"), StudioSet("Terrazzo", .terrazzo, "F3EFE8", "D98C6A"), StudioSet("Night terrazzo", .terrazzo, "2A2C33", "7FB8AE"),
        StudioSet("Neon room", .neon, "12101F", "FF3FD0"), StudioSet("Cyan room", .neon, "0B1520", "2FE0FF"), StudioSet("Spotlight", .spot, "101114", "8D94A3"), StudioSet("Gold spot", .spot, "1A1208", "D9A441"),
        StudioSet("Dunes", .dunes, "F2C48D", "B8703F"), StudioSet("Blue hills", .dunes, "C8D8EE", "4A6CA8"), StudioSet("Paper waves", .waves, "FCE3D6", "F0A58A"), StudioSet("Deep waves", .waves, "BFE3EC", "1F6F8B"),
    ]

    // MARK: Drawing

    func draw(size: CGSize, maxSide: Double) -> CGImage? {
        let k = min(1, maxSide / max(size.width, size.height)), px = CGSize(width: max((size.width * k).rounded(), 8), height: max((size.height * k).rounded(), 8))
        let base = ContentDrawing.renderer(px).image { paint($0.cgContext, px) }
        guard let cg = base.cgImage else { return nil }
        // A little grain keeps wide gradients from showing bands.
        let box = CGRect(origin: .zero, size: px)
        let grain = CIFilter(name: "CIRandomGenerator")!.outputImage!.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0.02, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0.02, y: 0, z: 0, w: 0), "inputBVector": CIVector(x: 0.02, y: 0, z: 0, w: 0),
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0), "inputBiasVector": CIVector(x: -0.01, y: -0.01, z: -0.01, w: 1)]).cropped(to: box)
        let out = grain.applyingFilter("CILinearDodgeBlendMode", parameters: [kCIInputBackgroundImageKey: CIImage(cgImage: cg)]).cropped(to: box)
        return ImageKit.ciContext.createCGImage(out, from: box, format: .RGBA8, colorSpace: ImageKit.sRGB) ?? cg
    }

    private static let store: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.countLimit = 80; return c }()
    @concurrent static func thumbnail(_ s: StudioSet) async -> CGImage? {
        if let hit = store.object(forKey: s.id as NSString) { return hit }
        let made = s.draw(size: CGSize(width: 220, height: 220), maxSide: 220)
        if let made { store.setObject(made, forKey: s.id as NSString) }
        return made
    }

    private func mix(_ t: Double) -> RGBA { a.mixed(b, t) }

    private func paint(_ c: CGContext, _ s: CGSize) {
        let w = s.width, h = s.height, u = min(w, h), box = CGRect(origin: .zero, size: s), floor = h * 0.74
        func fill(_ r: CGRect, _ stops: [(Double, RGBA)], from: CGPoint, to: CGPoint) {
            c.saveGState(); c.clip(to: r)
            c.drawLinearGradient(CGGradient(colorsSpace: ImageKit.sRGB, colors: stops.map(\.1.cgColor) as CFArray, locations: stops.map { CGFloat($0.0) })!, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            c.restoreGState()
        }
        func glow(_ at: CGPoint, _ r: Double, _ color: RGBA, _ alpha: Double) {
            var x = color; x.a = alpha; var y = color; y.a = 0
            c.drawRadialGradient(CGGradient(colorsSpace: ImageKit.sRGB, colors: [x.cgColor, y.cgColor] as CFArray, locations: [0, 1])!, startCenter: at, startRadius: 0, endCenter: at, endRadius: r, options: [])
        }
        /// A wall that curves into the floor, lit from the upper left.
        func sweep() {
            fill(box, [(0, mix(0.25)), (0.45, mix(0)), (0.70, mix(0.35)), (0.80, mix(0.12)), (1, mix(0.45))], from: .zero, to: CGPoint(x: 0, y: h))
            glow(CGPoint(x: w * 0.35, y: h * 0.3), u * 0.9, .white, a.luminance > 0.4 ? 0.35 : 0.10)
        }
        /// Soft shapes: drawn once into their own picture and blurred.
        func soft(_ blur: Double, _ alpha: Double, _ mode: CGBlendMode = .normal, _ draw: (CGContext) -> Void) {
            let i = ContentDrawing.renderer(s).image { draw($0.cgContext) }
            guard let cg = i.cgImage, let b = ImageKit.ciContext.createCGImage(CIImage(cgImage: cg).clampedToExtent().applyingGaussianBlur(sigma: blur), from: box) else { return }
            c.saveGState(); c.setAlpha(alpha); c.setBlendMode(mode); CanvasRenderer.draw(b, in: box, c); c.restoreGState()
        }
        var dice = SeededRandom(seed: UInt64(name.unicodeScalars.reduce(7) { $0 * 31 + Int($1.value) } & 0xFFFFFF))
        func r(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * dice.next() }

        switch kind {
        case .sweep: sweep()
        case .podium:
            sweep()
            let rx = min(w * 0.40, u * 0.46), ry = rx * 0.22, top = h * 0.80, deep = u * 0.12, x = w / 2
            soft(u * 0.03, 0.35, .multiply) { g in g.setFillColor(RGBA.black.cgColor); g.fillEllipse(in: CGRect(x: x - rx * 1.05, y: top + deep - ry * 0.7, width: rx * 2.1, height: ry * 2)) }
            let side = CGMutablePath()
            side.move(to: CGPoint(x: x - rx, y: top)); side.addLine(to: CGPoint(x: x - rx, y: top + deep))
            side.addQuadCurve(to: CGPoint(x: x + rx, y: top + deep), control: CGPoint(x: x, y: top + deep + ry * 2)); side.addLine(to: CGPoint(x: x + rx, y: top)); side.closeSubpath()
            c.saveGState(); c.addPath(side); c.clip()
            fill(CGRect(x: x - rx, y: top, width: rx * 2, height: deep + ry * 2), [(0, mix(0.55)), (0.3, mix(0.2)), (0.7, mix(0.6)), (1, mix(1))], from: CGPoint(x: x - rx, y: 0), to: CGPoint(x: x + rx, y: 0))
            c.restoreGState()
            c.saveGState(); c.addEllipse(in: CGRect(x: x - rx, y: top - ry, width: rx * 2, height: ry * 2)); c.clip()
            fill(CGRect(x: x - rx, y: top - ry, width: rx * 2, height: ry * 2), [(0, mix(0).mixed(.white, 0.35)), (1, mix(0.35))], from: CGPoint(x: x - rx, y: top - ry), to: CGPoint(x: x + rx, y: top + ry))
            c.restoreGState()
        case .arch:
            sweep()
            let aw = min(w * 0.62, u * 0.68), x = w / 2 - aw / 2, top = floor - min(h * 0.6, aw * 1.25)
            func arch(_ d: Double) -> CGPath {
                let p = CGMutablePath(), q = aw / 2 - d
                p.move(to: CGPoint(x: x + d, y: floor)); p.addLine(to: CGPoint(x: x + d, y: top + aw / 2)); p.addArc(center: CGPoint(x: w / 2, y: top + aw / 2), radius: q, startAngle: .pi, endAngle: 0, clockwise: false); p.addLine(to: CGPoint(x: x + aw - d, y: floor)); p.closeSubpath()
                return p
            }
            c.saveGState(); c.addPath(arch(0)); c.clip(); fill(box, [(0, mix(0.95)), (1, mix(0.65))], from: CGPoint(x: 0, y: top), to: CGPoint(x: 0, y: floor))
            c.setShadow(offset: CGSize(width: u * 0.03, height: u * 0.02), blur: u * 0.06, color: CGColor(gray: 0, alpha: 0.35))
            let outer = CGMutablePath(); outer.addRect(box.insetBy(dx: -u, dy: -u)); outer.addPath(arch(0)); c.addPath(outer); c.setFillColor(mix(0.1).cgColor); c.fillPath(using: .evenOdd)
            c.restoreGState()
        case .window:
            sweep()
            soft(u * 0.008, 0.55, .softLight) { g in
                g.setFillColor(RGBA.white.cgColor); g.translateBy(x: w * 0.2, y: h * 0.02); g.concatenate(CGAffineTransform(a: 1, b: 0.28, c: -0.35, d: 1, tx: 0, ty: 0))
                let pw = u * 0.23, ph = u * 0.26, gap = u * 0.03
                for x in 0..<3 { for y in 0..<4 { g.fill(CGRect(x: w * 0.12 + Double(x) * (pw + gap), y: Double(y) * (ph + gap), width: pw, height: ph)) } }
            }
            glow(CGPoint(x: w * 0.15, y: 0), u, RGBA(r: 1, g: 0.95, b: 0.82), 0.3)
        case .leaves:
            sweep()
            soft(u * 0.012, 0.30, .multiply) { g in
                g.setFillColor(mix(1).mixed(.black, 0.65).cgColor)
                for stem in 0..<4 {
                    let from = CGPoint(x: w * (stem < 2 ? -0.05 : 1.05), y: h * r(-0.05, 0.4)), aim = stem < 2 ? r(0.1, 0.9) : .pi - r(0.1, 0.9), length = u * r(0.55, 0.85)
                    for n in 0..<16 {
                        let t = Double(n) / 15, p = CGPoint(x: from.x + cos(aim) * length * t, y: from.y + sin(aim) * length * t + u * 0.12 * t * t)
                        for side in [-1.0, 1] {
                            g.saveGState(); g.translateBy(x: p.x, y: p.y); g.rotate(by: aim + side * (1.0 - 0.45 * t))
                            let l = u * 0.2 * (1 - 0.55 * t); g.fillEllipse(in: CGRect(x: 0, y: -l * 0.09, width: l, height: l * 0.18)); g.restoreGState()
                        }
                    }
                }
            }
        case .marble, .concrete, .wood, .sky, .silk: texture(c, s)
        case .bokeh:
            fill(box, [(0, a), (1, a.mixed(b, 0.18))], from: .zero, to: CGPoint(x: 0, y: h))
            for pass in 0..<2 {
                soft(u * (pass == 0 ? 0.02 : 0.004), 0.75, .plusLighter) { g in
                    for _ in 0..<26 {
                        let q = u * r(0.02, 0.085), p = CGPoint(x: r(0, w), y: r(0, h * 0.85)); var x = b.mixed([.white, a, RGBA(r: 0.4, g: 0.7, b: 1)][Int(r(0, 2.99))], r(0, 0.6)); x.a = r(0.15, 0.55)
                        g.setFillColor(x.cgColor); g.fillEllipse(in: CGRect(x: p.x - q, y: p.y - q, width: q * 2, height: q * 2))
                    }
                }
            }
            fill(CGRect(x: 0, y: floor, width: w, height: h - floor), [(0, a.mixed(b, 0.10)), (1, a)], from: CGPoint(x: 0, y: floor), to: CGPoint(x: 0, y: h))
        case .terrazzo:
            c.setFillColor(a.cgColor); c.fill(box)
            for _ in 0..<Int(420 * w * h / (u * u)) {
                let q = u * r(0.004, 0.022), p = CGPoint(x: r(0, w), y: r(0, h)), n = Int(r(4, 7)), turn = r(0, 6), chip = CGMutablePath()
                for i in 0..<n { let g = turn + Double(i) / Double(n) * 2 * .pi, d = q * r(0.6, 1.3), z = CGPoint(x: p.x + cos(g) * d, y: p.y + sin(g) * d); i == 0 ? chip.move(to: z) : chip.addLine(to: z) }
                chip.closeSubpath(); c.addPath(chip); c.setFillColor([b, b.mixed(.white, 0.5), b.mixed(.black, 0.35), a.mixed(.black, 0.25)][Int(r(0, 3.99))].cgColor); c.fillPath()
            }
            glow(CGPoint(x: w * 0.3, y: h * 0.2), u, .white, 0.18)
        case .neon:
            fill(box, [(0, a), (0.74, a.mixed(b, 0.22)), (0.745, a.mixed(.black, 0.4)), (1, a.mixed(b, 0.10))], from: .zero, to: CGPoint(x: 0, y: h))
            let other = RGBA(r: b.b, g: b.r * 0.4 + 0.3, b: 1)
            for (n, x) in [0.12, 0.88].enumerated() {
                let color = n == 0 ? b : other, tube = CGRect(x: w * x - u * 0.007, y: h * 0.1, width: u * 0.014, height: floor - h * 0.16)
                soft(u * 0.05, 0.9, .plusLighter) { g in g.setFillColor(color.cgColor); g.fill(tube.insetBy(dx: -u * 0.03, dy: 0)); g.fill(CGRect(x: tube.minX - u * 0.10, y: floor + u * 0.02, width: u * 0.22, height: h * 0.10)) }
                c.setFillColor(color.mixed(.white, 0.75).cgColor); c.addPath(CGPath(roundedRect: tube, cornerWidth: tube.width / 2, cornerHeight: tube.width / 2, transform: nil)); c.fillPath()
            }
        case .spot:
            c.setFillColor(a.cgColor); c.fill(box)
            glow(CGPoint(x: w / 2, y: h * 0.42), u * 0.75, b, 0.75)
            c.saveGState(); c.translateBy(x: w / 2, y: h * 0.84); c.scaleBy(x: 1, y: 0.28); glow(.zero, u * 0.55, b.mixed(.white, 0.4), 0.7); c.restoreGState()
        case .dunes:
            fill(box, [(0, a.mixed(.white, 0.55)), (1, a)], from: .zero, to: CGPoint(x: 0, y: h))
            glow(CGPoint(x: w * 0.72, y: h * 0.25), u * 0.5, .white, 0.7)
            for n in 0..<5 {
                let y = h * (0.45 + Double(n) * 0.12), p = CGMutablePath(), f = r(0.7, 1.5), o = r(0, 6), up = u * (0.05 + 0.012 * Double(n))
                p.move(to: CGPoint(x: 0, y: h)); for i in 0...60 { let x = Double(i) / 60; p.addLine(to: CGPoint(x: x * w, y: y + sin(x * 2 * .pi * f + o) * up)) }; p.addLine(to: CGPoint(x: w, y: h)); p.closeSubpath()
                c.saveGState(); c.addPath(p); c.clip(); fill(box, [(0, mix(0.12 + Double(n) * 0.17).mixed(.white, 0.12)), (1, mix(0.3 + Double(n) * 0.17))], from: CGPoint(x: 0, y: y - up), to: CGPoint(x: w * 0.3, y: h)); c.restoreGState()
            }
        case .waves:
            for n in 0..<9 {
                let y = h * (Double(n) / 9 - 0.02), p = CGMutablePath(), o = Double(n) * 1.1 + r(0, 1), up = u * 0.06
                p.move(to: CGPoint(x: -u, y: h + u)); p.addLine(to: CGPoint(x: -u, y: y)); for i in 0...60 { let x = Double(i) / 60; p.addLine(to: CGPoint(x: x * w, y: (n == 0 ? -u : y) + sin(x * 2 * .pi * 1.1 + o) * up)) }; p.addLine(to: CGPoint(x: w + u, y: h + u)); p.closeSubpath()
                c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -u * 0.008), blur: u * 0.03, color: CGColor(gray: 0, alpha: 0.28)); c.addPath(p); c.setFillColor(mix(Double(n) / 8).cgColor); c.fillPath(); c.restoreGState()
            }
        }
    }

    /// Stone, wood, cloth and clouds come from layered noise, worked out per pixel and drawn at most 900 pixels wide.
    private func texture(_ c: CGContext, _ s: CGSize) {
        let k = min(1, 900 / max(s.width, s.height)), w = max(Int(s.width * k), 4), h = max(Int(s.height * k), 4), u = Double(min(w, h))
        var px = [UInt8](repeating: 255, count: w * h * 4)
        let seed = Double(name.count) * 7.31
        px.withUnsafeMutableBufferPointer { buffer in
            nonisolated(unsafe) let out = buffer.baseAddress!
            let me = self
            DispatchQueue.concurrentPerform(iterations: h) { y in
                for x in 0..<w {
                    let p = me.tone(Double(x) / u, Double(y) / u, Double(y) / Double(h), seed), i = (y * w + x) * 4
                    out[i] = UInt8(min(max(p.r, 0), 1) * 255); out[i + 1] = UInt8(min(max(p.g, 0), 1) * 255); out[i + 2] = UInt8(min(max(p.b, 0), 1) * 255)
                }
            }
        }
        guard let data = CGDataProvider(data: Data(px) as CFData), let i = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: ImageKit.sRGB,
                                                                                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return }
        c.interpolationQuality = .high
        CanvasRenderer.draw(i, in: CGRect(origin: .zero, size: s), c)
    }

    private func tone(_ x: Double, _ y: Double, _ down: Double, _ seed: Double) -> RGBA {
        switch kind {
        case .marble:
            let wx = Noise.layered(x * 2.2 + seed, y * 2.2, 5), wy = Noise.layered(x * 2.2 + 9.2, y * 2.2 + seed, 5)
            let vein = pow(1 - abs(sin((x + y * 0.6) * 3.2 + wx * 7 + wy * 3)), 9), thin = pow(1 - abs(sin((x * 0.5 - y) * 6 + wy * 9)), 22), cloud = Noise.layered(x * 3 + wx, y * 3 + wy + seed, 4)
            return a.mixed(b, min(vein * 0.55 + thin * 0.35 + cloud * 0.10, 1))
        case .concrete:
            let n = Noise.layered(x * 3 + seed, y * 3, 6), fine = Noise.value(x * 160 + seed, y * 160), pit = pow(Noise.value(x * 45 + seed, y * 45 + 3), 14)
            return a.mixed(b, min(max((n - 0.35) * 1.1 + (fine - 0.5) * 0.14 + pit * 0.8, 0), 1))
        case .wood:
            let plank = floor(y * 3.2), inside = y * 3.2 - plank, o = plank * 17.3 + seed, warp = Noise.layered(x * 1.1 + o, y * 5, 3)
            let ring = 0.5 + 0.5 * sin((inside * 5 + warp * 5) * 4), fibre = Noise.value(x * 6 + o, y * 170), edge = min(inside, 1 - inside)
            return a.mixed(b, min(ring * 0.42 + fibre * 0.38 + 0.12 * Noise.value(o, 1), 1)).mixed(.black, edge < 0.012 ? 0.5 : 0)
        case .silk:
            let bend = Noise.layered(x * 1.3 + seed, y * 1.3, 3), f = 0.5 + 0.5 * sin((x * 0.9 + y * 0.5 + bend * 1.3) * 10), g = 0.5 + 0.5 * sin((x * 0.4 - y * 0.8 + bend * 2) * 6)
            return a.mixed(b, 1 - pow(f * 0.65 + g * 0.35, 1.4)).mixed(.white, pow(f * g, 7) * 0.35)
        default:
            // Sky: clouds that thin out toward the top.
            let sky = a.mixed(b, pow(down, 0.8)), n = Noise.layered(x * 1.6 + seed + Noise.layered(x * 3, y * 3, 3) * 0.5, y * 3.2, 6)
            return sky.mixed(RGBA(r: 1, g: 0.985, b: 0.965), min(max((n - 0.48) * 3, 0), 1) * (0.35 + 0.55 * down))
        }
    }
}

nonisolated enum Noise {
    private static func hash(_ x: Int, _ y: Int) -> Double {
        var h = UInt64(bitPattern: Int64(x &* 374_761_393 &+ y &* 668_265_263))
        h = (h ^ (h >> 13)) &* 1_274_126_177
        return Double((h ^ (h >> 16)) & 0xFFFF) / 65535
    }
    static func value(_ x: Double, _ y: Double) -> Double {
        let ix = floor(x), iy = floor(y), fx = x - ix, fy = y - iy, u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy), a = Int(ix), b = Int(iy)
        let top = hash(a, b) + (hash(a + 1, b) - hash(a, b)) * u, low = hash(a, b + 1) + (hash(a + 1, b + 1) - hash(a, b + 1)) * u
        return top + (low - top) * v
    }
    /// Several sizes of noise added up, 0...1.
    static func layered(_ x: Double, _ y: Double, _ n: Int) -> Double {
        var sum = 0.0, k = 0.5, f = 1.0, all = 0.0
        for i in 0..<n { sum += value(x * f + Double(i) * 19.7, y * f - Double(i) * 7.1) * k; all += k; k *= 0.5; f *= 2.03 }
        return sum / all
    }
}

nonisolated extension RGBA {
    func mixed(_ o: RGBA, _ t: Double) -> RGBA { RGBA(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t, a: a + (o.a - a) * t) }
}
