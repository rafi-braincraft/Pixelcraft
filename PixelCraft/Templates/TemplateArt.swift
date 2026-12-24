import CoreGraphics
import UIKit

/// Scenes that fill their place, for templates that show a whole photo.
nonisolated enum ArtScene: String, CaseIterable, Sendable {
    case mountains, beach, city, night, street, forest, desert, lake, snow, fireworks, stage, meadow
    case room, kitchen, home, desk, table, gym, studio, sky, road, petals, aisle, drapes, stars, court, market, clouds
}

/// The pictures in the empty places of a template. They are drawn when needed and never stored: an asset id such as `art:bottle:E07A5F:F4F1DE` says it all.
///
/// - `art:<thing>:<colour>:<colour>` a single thing on a clear background
/// - `art:<scene>:<colour>:<colour>` a scene
/// - `art:<thing>@<studio>:<colour>:<colour>` a thing standing in a studio, or a person in front of its wall
/// - the same with `~w` after the studio: lying instead of standing
/// - `art:set:<studio>:<width>x<height>` an empty studio, as a background
nonisolated enum TemplateArt {
    static let prefix = "art:"
    static func isArt(_ id: String?) -> Bool { id?.hasPrefix(prefix) == true }

    static func size(_ id: String) -> CGSize {
        let w = id.split(separator: ":").map(String.init)
        guard w.count > 1, !w[1].contains("@"), let t = ArtThing(rawValue: w[1]) else { return w.count > 1 && w[1].hasSuffix("~w") ? CGSize(width: 1500, height: 1000) : CGSize(width: 1000, height: 1250) }
        return t.size
    }

    static func picture(_ id: String) -> CGImage? {
        let w = id.split(separator: ":").map(String.init)
        guard w.count == 4, w[0] == "art" else { return nil }
        if w[1] == "set" {
            let s = w[3].split(separator: "x").compactMap { Double($0) }
            return s.count == 2 ? StudioSet.all.first { $0.name == w[2] }?.draw(size: CGSize(width: s[0], height: s[1]), maxSide: 1600) : nil
        }
        guard let a = RGBA(hex: w[2]), let b = RGBA(hex: w[3]) else { return nil }
        if let t = ArtThing(rawValue: w[1]) { return ContentDrawing.renderer(t.size).image { t.draw(Pen(c: $0.cgContext, a: a, b: b)) }.cgImage }
        let size = Self.size(id), wide = w[1].hasSuffix("~w")
        if let s = ArtScene(rawValue: w[1]) { return ContentDrawing.renderer(size).image { s.draw(Pen(c: $0.cgContext, a: a, b: b)) }.cgImage }
        let parts = w[1].replacingOccurrences(of: "~w", with: "").split(separator: "@").map(String.init)
        guard parts.count == 2, let t = ArtThing(rawValue: parts[0]), let back = StudioSet.all.first(where: { $0.name == parts[1] })?.draw(size: size, maxSide: max(size.width, size.height)) else { return nil }
        let person = [.woman, .man, .girl, .boy].contains(t), box = wide ? CGSize(width: 900, height: person ? 880 : 620) : person ? CGSize(width: 960, height: 1080) : CGSize(width: 640, height: 720)
        let k = min(box.width / t.size.width, box.height / t.size.height), shown = CGSize(width: t.size.width * k, height: t.size.height * k)
        return ContentDrawing.renderer(size).image { g in
            UIImage(cgImage: back).draw(in: CGRect(origin: .zero, size: size))
            let p = Pen(c: g.cgContext, a: a, b: b), floor = person ? size.height : size.height * 0.83
            if !person { p.shadow(size.width / 2, floor - 6, shown.width * 0.66, 0.42) }
            g.cgContext.translateBy(x: size.width / 2 - shown.width / 2, y: floor - shown.height); g.cgContext.scaleBy(x: k, y: k); t.draw(p)
        }.cgImage
    }

    /// The colour of a studio's wall, to match one to a design.
    static func studio(near c: RGBA, _ turn: Int = 0, arch: Bool = true) -> String {
        let plain = StudioSet.all.filter { [.sweep, .podium, .window, .leaves].contains($0.kind) || arch && $0.kind == .arch }
        func far(_ s: StudioSet) -> Double { let r = s.a.r - c.r, g = s.a.g - c.g, b = s.a.b - c.b; return r * r + g * g + b * b }
        let near = plain.sorted { far($0) < far($1) }
        return near[turn % 4].name
    }
}

nonisolated extension ArtScene {
    func draw(_ p: Pen) {
        let a = p.a, b = p.b, W = 1000.0, H = 1250.0, all = p.box(0, 0, W, H), c = p.c
        var dice = SeededRandom(seed: UInt64(ArtScene.allCases.firstIndex(of: self)! + 3))
        func r(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * dice.next() }
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        func hex(_ s: String) -> RGBA { RGBA(hex: s)! }
        func sky(_ k: [String], to y: Double = H) { p.run(all, k.map(hex), from: .zero, to: at(0, y)) }
        func glow(_ x: Double, _ y: Double, _ radius: Double, _ color: RGBA, _ alpha: Double) {
            var u = color; u.a = alpha; var v = color; v.a = 0
            c.drawRadialGradient(CGGradient(colorsSpace: ImageKit.sRGB, colors: [u.cgColor, v.cgColor] as CFArray, locations: [0, 1])!, startCenter: at(x, y), startRadius: 0, endCenter: at(x, y), endRadius: radius, options: [])
        }
        /// A ridge from edge to edge, filled to the bottom.
        func ridge(_ y: Double, _ rough: Double, _ steps: Int, _ colors: [RGBA]) {
            let q = UIBezierPath(); q.move(to: at(-20, H + 10)); q.addLine(to: at(-20, y + r(-rough, rough)))
            for i in 1...steps { q.addLine(to: at(1040 * Double(i) / Double(steps) - 20, y + (i % 2 == 0 ? 1 : -1) * r(rough * 0.3, rough))) }
            q.addLine(to: at(1020, H + 10)); q.close(); p.run(q, colors, from: at(0, y - rough), to: at(0, H))
        }
        func hill(_ y: Double, _ lift: Double, _ shift: Double, _ colors: [RGBA]) {
            let q = UIBezierPath(); q.move(to: at(-10, H + 10)); q.addLine(to: at(-10, y)); q.addCurve(to: at(1010, y + shift), controlPoint1: at(320, y - lift), controlPoint2: at(660, y + lift)); q.addLine(to: at(1010, H + 10)); q.close(); p.run(q, colors, from: at(0, y - lift), to: at(0, H))
        }
        func cloud(_ x: Double, _ y: Double, _ s: Double, _ alpha: Double = 0.9) { let q = p.box(x - 150 * s, y + 10 * s, 310 * s, 54 * s, 27 * s); for (dx, dy, d) in [(-90.0, 10.0, 60.0), (-30, -20, 80), (50, -8, 68), (110, 16, 48)] { q.append(p.disc(x + dx * s, y + dy * s, d * s)) }; p.flat(q, .white, alpha) }
        func pine(_ x: Double, _ y: Double, _ s: Double, _ k: RGBA) { p.flat(p.box(x - 8 * s, y - 20 * s, 16 * s, 40 * s), hex("4A3022")); for (dy, w) in [(-10.0, 120.0), (-80, 96), (-140, 70)] { p.top(p.poly([x, y + dy * s - 110 * s, x + w * s / 2, y + dy * s, x - w * s / 2, y + dy * s]), k, 0.14) } }
        func window(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { p.flat(p.box(x - 18, y - 18, w + 36, h + 36, 6), .white); p.run(p.box(x, y, w, h), [hex("BFE1F6"), hex("EAF6FB")], from: at(x, y), to: at(x, y + h)); cloud(x + w * 0.6, y + h * 0.3, w / 700); p.flat(p.box(x + w / 2 - 7, y, 14, h), .white); p.flat(p.box(x, y + h / 2 - 7, w, 14), .white) }
        func thing(_ t: ArtThing, _ x: Double, _ floor: Double, _ width: Double, shadow: Bool = true) {
            let k = width / t.size.width
            if shadow { p.shadow(x, floor - 4, width * 0.62, 0.32) }
            c.saveGState(); c.translateBy(x: x - width / 2, y: floor - t.size.height * k); c.scaleBy(x: k, y: k); t.draw(p); c.restoreGState()
        }
        func boards(_ y: Double, _ k: RGBA) { p.run(p.box(0, y, W, H - y), [k.mixed(.white, 0.1), k.mixed(.black, 0.16)], from: at(0, y), to: at(0, H)); for i in 1..<6 { let d = pow(Double(i) / 6, 1.6) * (H - y); p.flat(p.box(0, y + d, W, 3), .black, 0.12) } }

        switch self {
        case .mountains: sky(["5D8FD0", "BCD9F0", "FCE3C5"], to: 760); p.ball(p.disc(720, 300, 74), hex("FFF1C4")); cloud(230, 260, 1); cloud(860, 440, 0.7, 0.7); ridge(640, 190, 6, [hex("8CA3CC"), hex("B9C7E0")]); ridge(780, 170, 7, [hex("56709F"), hex("8297BF")]); ridge(960, 90, 9, [hex("2F4F5E"), hex("1C3440")]); for i in 0..<14 { pine(Double(i) * 78 + r(-20, 20), r(1130, 1240), r(0.8, 1.4), hex("1F4A3C")) }
        case .beach: sky(["3E9BD8", "A9DDF2", "FCEBCF"], to: 620); p.ball(p.disc(260, 260, 82), hex("FFF3C0")); cloud(720, 220, 1.1); cloud(420, 400, 0.6, 0.8); p.run(p.box(0, 600, W, 400), [hex("1C86B8"), hex("49C5CF"), hex("9BE6DF")], from: at(0, 600), to: at(0, 980)); for _ in 0..<16 { p.flat(p.box(r(0, 900), r(630, 850), r(50, 150), 6, 3), .white, 0.5) }; hill(930, 40, 60, [hex("FFFFFF"), hex("FFFFFF")]); hill(955, 40, 60, [hex("F7E0B5"), hex("E6BF82")])
            p.line(p.path { $0.move(to: at(690, 1130)); $0.addLine(to: at(640, 800)) }, .white, 14); p.top(p.path { q in q.move(to: at(420, 850)); q.addCurve(to: at(880, 780), controlPoint1: at(470, 660), controlPoint2: at(760, 610)); q.addQuadCurve(to: at(420, 850), controlPoint: at(640, 760)) }, a); p.top(p.path { q in q.move(to: at(560, 792)); q.addQuadCurve(to: at(640, 690), controlPoint: at(560, 720)); q.addQuadCurve(to: at(740, 772), controlPoint: at(730, 700)); q.addQuadCurve(to: at(560, 792), controlPoint: at(650, 762)) }, .white); p.shadow(690, 1136, 150); p.top(p.poly([330, 1090, 600, 1090, 540, 1170, 260, 1170]), b)
        case .city: sky(["F6A66B", "FBD3A2", "FCEFD9"], to: 900); p.ball(p.disc(500, 520, 130), hex("FFF0C9")); for (y, k, n) in [(560.0, "D99A86", 11), (690, "9A6A7E", 9), (850, "4A3B5C", 7)] { for i in 0..<n { let w = W / Double(n) + 10, x = Double(i) * W / Double(n), top = y + r(-170, 110); p.run(p.box(x, top, w, H - top), [hex(k), hex(k).mixed(.black, 0.18)], from: at(0, top), to: at(0, H)); if k != "D99A86" { for wy in stride(from: top + 34, to: H - 20, by: 54) { for wx in stride(from: x + 18, to: x + w - 30, by: 38) where dice.next() > 0.45 { p.flat(p.box(wx, wy, 16, 24, 2), hex("FFDf8E"), 0.75) } } } } }
        case .night: sky(["0B1033", "27306B", "6A4C93"], to: 1000); for _ in 0..<130 { p.flat(p.disc(r(0, W), r(0, 720), r(1, 3.6)), .white, r(0.4, 1)) }; p.ball(p.disc(720, 260, 92), hex("FFF3D0")); p.flat(p.disc(760, 236, 80), hex("1E2657"), 0.92); for i in 0..<9 { let x = Double(i) * 116, top = r(640, 940); p.run(p.box(x, top, 124, H - top), [hex("141735"), hex("0A0C20")], from: at(0, top), to: at(0, H)); for wy in stride(from: top + 30, to: H - 20, by: 48) { for wx in stride(from: x + 16, to: x + 100, by: 34) where dice.next() > 0.5 { p.flat(p.box(wx, wy, 16, 22, 2), dice.next() > 0.7 ? a : hex("FFD87A"), 0.9) } } }
        case .street: sky(["BFE0F2", "F8F1E4"], to: 500); for (i, k) in [a, hex("F2E3C9"), b].enumerated() { let x = Double(i) * 340 - 10, k = k.mixed(.white, 0.25); p.run(p.box(x, 200 + Double(i % 2) * 70, 344, 900), [k, k.mixed(.black, 0.1)], from: at(0, 200), to: at(0, 1100)); for wy in [330.0, 560] { for wx in [50.0, 200] { p.flat(p.box(x + wx, wy, 100, 150, 8), .white); p.run(p.box(x + wx + 10, wy + 10, 80, 130), [hex("8FBAD0"), hex("CDE4EE")], from: at(0, wy), to: at(0, wy + 140)) } }; p.top(p.box(x + 30, 860, 284, 240, 6), dark); p.run(p.box(x + 46, 876, 252, 210), [hex("FFE9B8"), hex("F3C87D")], from: at(0, 876), to: at(0, 1086)); for s in 0..<6 { p.flat(p.box(x + 20 + Double(s) * 51, 800, 51, 80, 4), s % 2 == 0 ? .white : k.mixed(.black, 0.35)) } }; p.run(p.box(0, 1090, W, 160), [hex("C9C4BC"), hex("A39E97")], from: at(0, 1090), to: at(0, H)); thing(.plant, 350, 1130, 120); thing(.plant, 690, 1130, 120)
        case .forest: sky(["DDEBD2", "9CC49A", "3F6F4B"]); glow(500, 260, 560, hex("FFFBE0"), 0.9); for (n, k, s) in [(13, "8FB890", 1.7), (10, "5E9168", 2.3), (7, "2F5F41", 3.1)] { for i in 0..<n { pine(Double(i) * W / Double(n - 1) + r(-30, 30), 620 + s * 200, s, hex(k)) } }; hill(1130, 30, -20, [hex("3B6B3E"), hex("1F4027")])
        case .desert: sky(["F08A5D", "F9C784", "FCE7B8"], to: 760); p.ball(p.disc(320, 420, 110), hex("FFF1C9")); hill(720, 120, 40, [hex("E8A25C"), hex("D07F3D")]); hill(880, -110, -40, [hex("D98B48"), hex("B3622B")]); hill(1040, 90, 60, [hex("C06D33"), hex("8C441D")]); for (x, y, s) in [(780.0, 960.0, 1.0), (180, 1090, 0.7)] { p.tube(p.box(x - 26 * s, y - 260 * s, 52 * s, 280 * s, 26 * s), hex("4F7F56")); p.tube(p.box(x - 96 * s, y - 180 * s, 40 * s, 100 * s, 20 * s), hex("4F7F56")); p.flat(p.box(x - 90 * s, y - 110 * s, 80 * s, 34 * s, 17 * s), hex("4F7F56")); p.tube(p.box(x + 56 * s, y - 220 * s, 40 * s, 110 * s, 20 * s), hex("4F7F56")); p.flat(p.box(x + 10 * s, y - 140 * s, 80 * s, 34 * s, 17 * s), hex("4F7F56")) }
        case .lake: sky(["F7B79B", "F9DCC0", "D9E6EE"], to: 640); ridge(520, 150, 5, [hex("8796B8"), hex("A7B3CC")]); ridge(610, 80, 8, [hex("4C6484"), hex("5E7896")]); p.run(p.box(0, 690, W, 560), [hex("F4CDB2"), hex("7F9DB8"), hex("33597A")], from: at(0, 690), to: at(0, H)); for i in 0..<20 { p.flat(p.box(r(0, 860), 720 + Double(i) * 20, r(40, 200), 4, 2), .white, 0.35) }; p.top(p.poly([420, 1250, 480, 800, 560, 800, 660, 1250]), hex("8A5A3A")); for i in 0..<9 { let y = 820 + pow(Double(i) / 9, 1.5) * 430; p.flat(p.box(400, y, 280, 4 + Double(i)), .black, 0.25) }; for i in 0..<6 { pine(r(0, 200), 760 + Double(i) * 6, 0.9, hex("26453F")); pine(r(820, 1000), 760, 1, hex("26453F")) }
        case .snow: sky(["A9C6E4", "E3EFF8", "FFFFFF"], to: 800); hill(680, 90, 50, [.white, hex("D3E2F0")]); for i in 0..<9 { pine(Double(i) * 125 + r(-20, 20), r(830, 960), r(1.4, 2.1), hex("4C7A78")) }; hill(980, -50, -20, [.white, hex("C9DAEA")]); thing(.house, 660, 1100, 300, shadow: false); for _ in 0..<150 { p.flat(p.disc(r(0, W), r(0, H), r(2, 8)), .white, r(0.5, 1)) }
        case .fireworks: sky(["070B22", "1B1E4B", "43306B"]); for (x, y, q, k) in [(300.0, 330.0, 240.0, a), (720, 260, 200, b), (560, 600, 260, hex("FFD36B")), (200, 720, 150, b), (850, 640, 170, a)] { glow(x, y, q * 1.1, k, 0.4); for i in 0..<26 { let t = Double(i) * 2 * .pi / 26; for s in 1...7 { let d = q * Double(s) / 7; p.flat(p.disc(x + cos(t) * d, y + sin(t) * d + pow(Double(s) / 7, 2) * 16, 2 + Double(s) * 0.7), k.mixed(.white, 0.35), 0.25 + Double(s) / 10) } } }; for i in 0..<12 { let x = Double(i) * 86, top = r(980, 1130); p.flat(p.box(x, top, 90, H - top), hex("05060F")) }
        case .stage: sky(["0C0716", "1D0F33", "2A1440"]); for (x, t, k) in [(120.0, 24.0, a), (350, 8, b), (650, -8, a), (880, -24, b)] { p.turned(t, x, 0) { let q = p.poly([x - 16, 0, x + 16, 0, x + 170, 1250, x - 170, 1250]); var u = k; u.a = 0.62; var v = k; v.a = 0; p.run(q, [u, v], from: at(x, 0), to: at(x, 1150)) } }; glow(500, 900, 520, a, 0.45); p.run(p.box(0, 900, W, 350), [hex("150B24"), hex("06030C")], from: at(0, 900), to: at(0, H)); for i in 0..<34 { let x = Double(i) * 31, y = r(1010, 1080); p.flat(p.disc(x, y, 34), hex("05030A")); p.flat(p.box(x - 40, y + 22, 80, 260, 30), hex("05030A")); if i % 4 == 1 { p.line(p.path { $0.move(to: at(x - 20, y + 50)); $0.addLine(to: at(x - 44, y - 90)) }, hex("05030A"), 20) } }; thing(.mic, 500, 930, 90, shadow: false)
        case .meadow: sky(["7CC0EA", "D6EEF8", "FDF7E0"], to: 700); cloud(260, 240, 1.2); cloud(760, 340, 0.8); hill(680, 80, 20, [hex("A6D27C"), hex("6FAE55")]); hill(840, -60, -30, [hex("83BF5F"), hex("3F8743")]); for i in 0..<46 { let y = 860 + pow(Double(i) / 46, 1.2) * 380, s = 14 + (y - 860) * 0.12, x = r(0, W); p.line(p.path { $0.move(to: at(x, y)); $0.addLine(to: at(x, y + s * 2.4)) }, hex("2F6E37"), s * 0.16); p.bloom(x, y, s, [a, b, .white, hex("FF9DB5")][i % 4].mixed(.white, 0.15), 6) }
        case .room: p.run(all, [a.mixed(.white, 0.72), a.mixed(.white, 0.55)], from: .zero, to: at(0, 960)); boards(940, hex("C99B6B")); p.flat(p.box(0, 916, W, 26), .white, 0.9); window(90, 180, 330, 440); p.flat(p.box(590, 230, 250, 320, 4), .white); p.top(p.box(614, 254, 202, 272), b); p.ball(p.disc(715, 390, 62), Pen.light); p.shadow(560, 1090, 520, 0.3); p.top(p.oval(140, 1040, 840, 140), Pen.light, 0.06); thing(.sofa, 560, 1080, 720); thing(.plant, 120, 1070, 210); thing(.lamp, 905, 1060, 190, shadow: false)
        case .kitchen: p.run(all, [hex("F4EFE6"), hex("E6DED0")], from: .zero, to: at(0, H)); for y in stride(from: 380.0, to: 800, by: 70) { for x in stride(from: 0.0, to: W, by: 125) { p.flat(p.box(x + 3, y + 3, 119, 64, 4), .white, 0.8) } }; for x in [20.0, 350, 680] { p.top(p.box(x, 40, 300, 310, 10), a.mixed(.white, 0.12), 0.06); p.flat(p.disc(x + 150, 320, 11), Pen.gold) }; p.top(p.box(0, 800, W, 46), hex("8A5A3A")); for x in [0.0, 333, 666] { p.top(p.box(x + 8, 856, 318, 410, 8), a, 0.08); p.flat(p.box(x + 110, 890, 110, 14, 7), Pen.gold) }; thing(.mug, 200, 804, 150); thing(.bread, 500, 806, 270); thing(.plant, 820, 804, 170)
        case .home: sky(["79BCE8", "DDF0FA"], to: 800); cloud(230, 220, 1.1); cloud(800, 320, 0.8); for (x, y, q) in [(80.0, 760.0, 200.0), (930, 740, 220)] { p.ball(p.disc(x, y, q), hex("5E9B5A")) }; hill(900, 20, 10, [hex("8CC46B"), hex("4E9149")]); thing(.house, 500, 1010, 800, shadow: false); p.top(p.poly([440, 1010, 570, 1010, 680, 1250, 320, 1250]), hex("DDD3C3"))
        case .desk: p.run(all, [hex("E9D3B4"), hex("D2B287")], from: .zero, to: at(W, H)); for i in 0..<9 { p.flat(p.box(0, Double(i) * 144 + 90, W, 3), .black, 0.07) }; p.turned(-7, 500, 520) { p.flat(p.box(196, 266, 640, 440, 26), .black, 0.16); p.top(p.box(180, 240, 640, 440, 26), hex("D5D8DE")); p.flat(p.box(206, 262, 588, 230, 10), dark); for y in 0..<4 { for x in 0..<11 { p.flat(p.box(214 + Double(x) * 52, 272 + Double(y) * 54, 44, 44, 8), hex("3B3C44")) } }; p.flat(p.box(400, 520, 200, 130, 12), hex("C2C6CE")) }
            p.flat(p.box(98, 768, 330, 420, 10), .black, 0.12); p.top(p.box(84, 750, 330, 420, 10), a); p.flat(p.box(120, 800, 180, 24, 8), Pen.light); p.flat(p.box(120, 850, 120, 14, 7), Pen.light, 0.7); p.flat(p.disc(772, 962, 160), .black, 0.12); p.ball(p.disc(760, 940, 160), b.mixed(.white, 0.3)); p.flat(p.disc(760, 940, 122), .white); p.ball(p.disc(760, 940, 108), hex("6B3E22")); p.turned(28, 500, 960) { p.tube(p.box(490, 780, 26, 380, 13), Pen.gold) }; p.leaf(960, 240, 300, 70, -30, Pen.green); p.leaf(980, 300, 300, 70, -80, Pen.green)
        case .table: p.run(all, [hex("F1ECE2"), hex("DFD6C6")], from: .zero, to: at(W, H)); func plate(_ x: Double, _ y: Double, _ q: Double, _ k: RGBA) { p.flat(p.disc(x + 14, y + 22, q), .black, 0.14); p.ball(p.disc(x, y, q), k); p.flat(p.disc(x, y, q * 0.76), .white, 0.55) }; plate(480, 560, 330, .white); for i in 0..<11 { p.turned(Double(i) * 33, 480, 560) { p.leaf(480, 540, 190, 64, 0, [hex("6DA544"), hex("8BC05A"), hex("4F8B3B")][i % 3]) } }; for (x, y, q, k) in [(400.0, 500.0, 48.0, "E2442F"), (560, 520, 52, "E2442F"), (470, 640, 46, "FFB52E"), (590, 640, 40, "F6E3B4"), (380, 620, 40, "F6E3B4"), (490, 540, 58, "F08A5D")] { p.ball(p.disc(x, y, q), hex(k)) }; plate(850, 180, 170, a.mixed(.white, 0.2)); p.ball(p.disc(850, 180, 116), hex("C8392B")); plate(170, 1060, 180, b.mixed(.white, 0.2)); p.ball(p.disc(170, 1060, 124), hex("6B3E22")); p.tube(p.box(880, 520, 26, 480, 13), Pen.steel); p.tube(p.box(934, 520, 26, 480, 13), Pen.steel); p.ball(p.oval(858, 480, 70, 120), Pen.steel); p.ball(p.disc(660, 1080, 100), hex("FFC845")); p.flat(p.disc(660, 1080, 78), hex("FFE9A6")); p.leaf(420, 1200, 170, 56, 60, Pen.green); p.leaf(80, 240, 200, 60, 30, Pen.green)
        case .gym: p.run(all, [hex("2B2E36"), hex("17191F")], from: .zero, to: at(0, H)); p.flat(p.box(0, 120, W, 90), a); glow(500, 0, 760, .white, 0.22); p.run(p.box(0, 930, W, 320), [hex("3A3D47"), hex("1E2027")], from: at(0, 930), to: at(0, H)); for y in [440.0, 640] { p.tube(p.box(70, y, 860, 18), Pen.steel); for i in 0..<5 { p.tube(p.box(110 + Double(i) * 170, y - 66, 120, 66, 20), i % 2 == 0 ? dark : a) } }; thing(.kettlebell, 300, 1090, 250); thing(.dumbbell, 690, 1120, 420)
        case .studio: p.run(all, [a.mixed(.white, 0.5), a.mixed(.white, 0.2), a.mixed(.white, 0.42), a], from: .zero, to: at(0, H)); glow(300, 300, 700, .white, 0.5)
        case .sky: sky(["4A90D9", "9CCBF0", "E9F5FC"]); for (x, y, s) in [(260.0, 330.0, 1.5), (760, 560, 1.7), (240, 820, 1.3), (780, 1060, 2.1), (640, 180, 0.8)] { cloud(x, y, s, 0.92) }
        case .road: sky(["F2A077", "FAD7A6", "FFF1D8"], to: 640); p.ball(p.disc(500, 560, 90), hex("FFF4CF")); ridge(560, 90, 7, [hex("8A6D8F"), hex("A98AA0")]); p.run(p.box(0, 650, W, 600), [hex("D9A25F"), hex("9C6A38")], from: at(0, 650), to: at(0, H)); p.run(p.poly([470, 650, 530, 650, 980, 1250, 20, 1250]), [hex("5A5563"), hex("2C2932")], from: at(0, 650), to: at(0, H)); for i in 0..<6 { let t = pow(Double(i) / 6, 1.8), y = 670 + t * 580, w = 4 + t * 30; p.flat(p.poly([500 - w / 2, y, 500 + w / 2, y, 500 + w * 0.7, y + 20 + t * 90, 500 - w * 0.7, y + 20 + t * 90]), hex("FFE08A")) }; thing(.car, 660, 1080, 420)
        case .petals: p.run(all, [a.mixed(.white, 0.8), a.mixed(.white, 0.62)], from: .zero, to: at(W, H)); for i in 0..<9 { p.leaf(r(0, W), r(200, H), r(180, 300), 54, r(-90, 90), Pen.green.mixed(.white, 0.2 * Double(i % 3))) }; for (x, y, q, k) in [(230.0, 270.0, 210.0, 0.0), (700, 200, 170, 0.5), (560, 620, 250, 0.2), (150, 800, 190, 0.5), (850, 850, 200, 0.05), (400, 1090, 210, 0.35), (880, 500, 120, 0.6), (740, 1160, 150, 0.6)] { p.bloom(x, y, q, (Int(x) % 3 == 0 ? b : a).mixed(.white, k), 9) }
        case .aisle: sky(["BFDDF0", "F7F1E6"], to: 800); hill(800, 30, 0, [hex("A9CC8C"), hex("6FA35F")]); p.top(p.poly([430, 830, 570, 830, 760, 1250, 240, 1250]), .white, 0.05); for side in [-1.0, 1] { p.tube(p.box(500 + side * 270 - 16, 330, 32, 560), hex("E9DCC8")) }; p.tube(p.box(214, 320, 572, 32), hex("E9DCC8")); p.flat(p.path { q in q.move(to: at(230, 352)); q.addQuadCurve(to: at(500, 380), controlPoint: at(360, 520)); q.addQuadCurve(to: at(770, 352), controlPoint: at(640, 520)); q.close() }, .white, 0.8); for (x, y, q) in [(230.0, 320.0, 76.0), (330, 296, 64), (430, 300, 52), (780, 330, 70), (690, 300, 56), (240, 430, 56), (770, 430, 48)] { p.bloom(x, y, q, (Int(q) % 4 == 0 ? a : b).mixed(.white, 0.35), 7) }; for i in 0..<5 { for side in [-1.0, 1] { let t = Double(i) / 4, x = 500 + side * (130 + t * 250), y = 880 + t * 330; p.bloom(x, y, 26 + t * 34, a.mixed(.white, 0.45), 6) } }
        case .drapes: p.run(all, [a, a.mixed(.black, 0.3)], from: .zero, to: at(0, H)); for i in 0..<11 { let x = Double(i) * 96 - 20, q = p.path { q in q.move(to: at(x, -10)); q.addCurve(to: at(x - 40, H + 10), controlPoint1: at(x + 60, 400), controlPoint2: at(x - 90, 800)); q.addLine(to: at(x + 50, H + 10)); q.addCurve(to: at(x + 70, -10), controlPoint1: at(x, 800), controlPoint2: at(x + 130, 400)); q.close() }; var u = RGBA.white; u.a = 0.22; var v = RGBA.black; v.a = 0.24; p.run(q, [u, v], from: at(x - 20, 0), to: at(x + 90, 0)) }
        case .stars: p.run(all, [a.mixed(.black, 0.45), a.mixed(.black, 0.7)], from: .zero, to: at(0, H)); for i in 0..<70 { let q = r(8, 44), x = r(0, W), y = r(0, H); p.flat(ContentDrawing.path(ShapeSpec(kind: .sparkle), in: CGRect(x: x, y: y, width: q, height: q)), i % 3 == 0 ? b : Pen.gold, r(0.35, 1)) }; glow(500, 560, 600, Pen.gold, 0.28)
        case .court: p.run(all, [a.mixed(.black, 0.1), a.mixed(.black, 0.35)], from: .zero, to: at(0, H)); p.line(p.disc(500, 1250, 420), .white, 12); p.line(p.path { $0.move(to: at(500, 0)); $0.addLine(to: at(500, H)) }, .white, 12); p.line(p.disc(500, 420, 200), .white, 12); thing(.ball, 610, 900, 330)
        case .market: p.run(all, [hex("F6E9CF"), hex("EAD3A8")], from: .zero, to: at(0, H)); for i in 0..<9 { p.flat(p.poly([Double(i) * 112, 0, Double(i) * 112 + 112, 0, Double(i) * 112 + 112, 250, Double(i) * 112 + 56, 300, Double(i) * 112, 250]), i % 2 == 0 ? a : Pen.light) }; for row in 0..<3 { let y = 640 + Double(row) * 220; for i in 0..<9 { let x = 70 + Double(i) * 108; p.ball(p.disc(x, y - 20 + r(-10, 10), 62), [hex("E2442F"), hex("F6A623"), hex("7DB63F")][(row + i / 3) % 3]) }; p.top(p.box(0, y + 10, W, 120, 8), Pen.wood); p.flat(p.box(0, y + 60, W, 4), .black, 0.2) }
        case .clouds: p.run(all, [a.mixed(.white, 0.35), b.mixed(.white, 0.55)], from: .zero, to: at(0, H)); for (x, y, s) in [(200.0, 980.0, 2.6), (700, 1090, 3.2), (460, 760, 1.4), (850, 360, 1.2), (160, 300, 1)] { cloud(x, y, s, 0.6) }
        }
    }
    private var dark: RGBA { Pen.dark }
}
