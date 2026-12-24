import CoreGraphics
import Foundation

/// Slides that belong together and pictures for videos.
nonisolated extension Layouts {
    // MARK: Three slides

    private static func slide(_ b: Board, _ n: Int, _ inset: Double = 0.09) -> CGRect { CGRect(x: b.page * Double(n), y: 0, width: b.page, height: b.H).insetBy(dx: b.page * inset, dy: b.page * inset) }
    private static func dots(_ b: inout Board, _ grounds: [RGBA]) { for p in 0..<3 { for i in 0..<3 { b.shape(.circle, b.square(b.page * (Double(p) + 0.5) + (Double(i) - 1) * b.u * 0.035, b.H - b.u * 0.055, b.u * (i == p ? 0.018 : 0.011)), b.read(grounds[p]), opacity: i == p ? 1 : 0.45) } } }

    static func slidesPoints(_ b: inout Board) {
        let g = b.pal.paper, c = b.pal.pop, e = b.pal.soft, p = b.page; b.rect(CGRect(x: p, y: 0, width: p, height: b.H), e); b.rect(CGRect(x: p * 2, y: 0, width: p, height: b.H), c); b.shape(.circle, b.square(p, b.H * 0.8, b.u * 0.46), c); b.shape(.circle, b.square(p * 2, b.H * 0.2, b.u * 0.4), g)
        b.stack(slide(b, 0).insetBy(dx: 0, dy: b.H * 0.06), .left, .middle, [b.kicker(g, 0.034), b.title(g, 0.17, 4), b.sub(g, 0.04, 3)]); let s = slide(b, 1); b.list(CGRect(x: s.minX, y: b.H * 0.1, width: s.width * 0.98, height: b.H * 0.58), Array(b.w.items.prefix(4)), on: e, mark: .number, size: 0.05)
        b.thing(CGRect(x: p * 2 + p * 0.2, y: b.H * 0.12, width: p * 0.6, height: b.H * 0.42), on: c); b.stack(CGRect(x: p * 2 + p * 0.09, y: b.H * 0.6, width: p * 0.82, height: b.H * 0.28), .centre, .middle, [b.title(c, 0.1, 2).saying("Save this for later"), b.pill(c)]); dots(&b, [g, e, c])
    }
    static func slidesPanorama(_ b: inout Board) {
        let g = b.pal.paper, p = b.page, d = b.deep; b.photo(CGRect(x: 0, y: 0, width: p * 2, height: b.H)); b.fade(CGRect(x: 0, y: b.H * 0.4, width: p * 2, height: b.H * 0.6), d, 0.9)
        b.stack(CGRect(x: p * 0.09, y: b.H * 0.45, width: p * 0.82, height: b.H * 0.44), .left, .bottom, [b.kicker(d, 0.034).tinted(b.pale), b.title(d, 0.15, 3).tinted(b.pale)]); b.stack(CGRect(x: p * 1.09, y: b.H * 0.6, width: p * 0.82, height: b.H * 0.29), .left, .bottom, [b.sub(d, 0.05, 4).tinted(b.pale)])
        let s = slide(b, 2); b.list(CGRect(x: s.minX, y: b.H * 0.12, width: s.width, height: b.H * 0.52), Array(b.w.items.prefix(4)), on: g, mark: .sparkle, size: 0.05); b.stack(CGRect(x: s.minX, y: b.H * 0.7, width: s.width, height: b.H * 0.19), .left, .middle, [b.pill(g, 0.042), b.site(g, 0.032)]); dots(&b, [d, d, g])
    }
    static func slidesNumbers(_ b: inout Board) {
        let tone = [b.pal.pop, b.pal.paper, b.pal.soft], p = b.page
        for i in 0..<3 { let g = tone[i], s = slide(b, i), rows = b.w.items; b.rect(CGRect(x: p * Double(i), y: 0, width: p, height: b.H), g); b.put(Board.Item(text: "\(i + 1)", font: b.look.head, size: b.H * 0.42, color: b.accent(g), name: "Number"), CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.38), .left, .top); let parts = rows.indices.contains(i) ? rows[i].split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) } : [b.w.title, b.w.sub]; b.stack(CGRect(x: s.minX, y: b.H * 0.48, width: s.width, height: b.H * 0.4), .left, .middle, [i == 0 ? b.kicker(g, 0.032) : b.small("", g), b.title(g, 0.12, 3).saying(parts[0]), b.sub(g, 0.042, 4).saying(parts.count > 1 ? parts[1] : b.w.sub)]) }; dots(&b, tone)
    }
    static func slidesWave(_ b: inout Board) {
        let g = b.pal.soft, c = b.pal.pop, p = b.page; b.back = .color(g); b.shape(.wave, CGRect(x: 0, y: b.H * 0.6, width: b.W, height: b.H * 0.4), c, points: 9, amount: 0.8); b.thing(CGRect(x: p * 0.68, y: b.H * 0.3, width: p * 0.64, height: b.H * 0.5), 0, on: g); b.thing(CGRect(x: p * 1.7, y: b.H * 0.34, width: p * 0.6, height: b.H * 0.46), 1, on: g, turn: 5)
        b.stack(CGRect(x: p * 0.08, y: b.H * 0.07, width: p * 0.84, height: b.H * 0.34), .left, .top, [b.kicker(g, 0.032), b.title(g, 0.14, 2)]); b.stack(CGRect(x: p * 1.12, y: b.H * 0.07, width: p * 0.76, height: b.H * 0.24), .centre, .middle, [b.sub(g, 0.046, 4)]); b.stack(CGRect(x: p * 2.1, y: b.H * 0.07, width: p * 0.82, height: b.H * 0.26), .right, .middle, [b.title(g, 0.1, 2).saying(b.w.cta.isEmpty ? "Link in bio" : b.w.cta), b.site(g, 0.034)]); dots(&b, [c, c, c])
    }
    static func slidesPhotos(_ b: inout Board) {
        let g = b.pal.paper, p = b.page, e = b.pal.soft; b.rect(CGRect(x: p * 0.62, y: b.H * 0.14, width: p * 1.76, height: b.H * 0.72), e, corner: b.u * 0.06); b.photo(CGRect(x: p * 0.56, y: b.H * 0.2, width: p * 0.74, height: b.H * 0.46), 0, corner: b.u * 0.04, turn: -3, border: .white, borderWidth: 0.025, shadow: true); b.photo(CGRect(x: p * 1.4, y: b.H * 0.36, width: p * 0.76, height: b.H * 0.46), 1, corner: b.u * 0.04, turn: 3, border: .white, borderWidth: 0.025, shadow: true); b.photo(CGRect(x: p * 2.3, y: b.H * 0.1, width: p * 0.6, height: b.H * 0.4), 2, corner: b.u * 0.04, turn: -2, border: .white, borderWidth: 0.025, shadow: true)
        b.stack(CGRect(x: p * 0.08, y: b.H * 0.12, width: p * 0.44, height: b.H * 0.56), .left, .middle, [b.kicker(g, 0.03), b.title(g, 0.12, 5)]); b.stack(CGRect(x: p * 1.36, y: b.H * 0.19, width: p * 0.58, height: b.H * 0.15), .left, .middle, [b.sub(e, 0.036, 4)]); b.stack(CGRect(x: p * 2.44, y: b.H * 0.56, width: p * 0.48, height: b.H * 0.28), .left, .middle, [b.pill(g, 0.038), b.site(g, 0.03)]); dots(&b, [g, g, g])
    }

    // MARK: Video pictures

    private static func loud(_ b: Board, _ on: RGBA, _ size: Double, _ lines: Int, edge: RGBA? = nil) -> Board.Item { b.title(on, size, lines).with { $0.caps = true; if let edge { $0.stroke = edge; $0.strokeWidth = 0.09 } } }

    static func thumbPerson(_ b: inout Board) {
        let g = b.pal.pop, on = b.read(g); b.back = .gradient(GradientFill(colors: [g.mixed(.white, 0.12), g.mixed(.black, 0.18)], angle: 20)); b.shape(.rays, b.square(b.W * 0.77, b.H * 0.6, b.W * 1.9), on, points: 13, opacity: 0.08); b.thing(CGRect(x: b.W * 0.55, y: b.H * 0.06, width: b.W * 0.44, height: b.H * 0.95), on: g, outline: .white); b.stack(CGRect(x: b.m, y: b.m, width: b.W * 0.52 - b.m, height: b.H - b.m * 2), .left, .middle, [loud(b, g, 0.32, 4), b.small(b.w.kicker, b.pal.ink, 0.05).with { $0.back = b.patch(g); $0.color = b.read(b.patch(g)); $0.gap = b.u * 0.06 }])
    }
    static func thumbPhoto(_ b: inout Board) {
        let d = b.deep, c = b.accent(d); b.photo(b.all); b.fade(b.r(0, 0.25, 1, 1), d, 0.95); b.stack(CGRect(x: b.m, y: b.H * 0.3, width: b.W - b.m * 2, height: b.H * 0.7 - b.m * 0.8), .left, .bottom, [b.kicker(d, 0.045).tinted(b.pale), loud(b, d, 0.26, 2).tinted(.white)]); b.rect(CGRect(x: 0, y: b.H - b.u * 0.022, width: b.W * 0.64, height: b.u * 0.022), c); if !b.w.big.isEmpty { b.badge(b.W * 0.87, b.H * 0.24, b.u * 0.36, b.pal.pop, turn: 8) }
    }
    static func versus(_ b: inout Board) {
        let l = b.pal.soft, r = b.pal.pop, names = b.w.items.count > 1 ? b.w.items : ["Old", "New"], y = b.H * 0.4; b.back = .color(l); b.rect(b.r(0.5, 0, 1, 1), r); b.thing(b.r(0.06, 0.08, 0.42, 0.64), 0, on: l); b.thing(b.r(0.58, 0.08, 0.94, 0.64), 1, on: r); for (n, c) in [l, r].enumerated() { b.put(b.small(names[n], c, 0.085).with { $0.font = b.look.head; $0.caps = true }, b.r(n == 0 ? 0.04 : 0.56, 0.665, n == 0 ? 0.44 : 0.96, 0.775)) }
        let badge = [b.pal.ink, b.pal.paper, RGBA.white, RGBA(hex: "111111")!].first { $0.far(l) > 0.4 && $0.far(r) > 0.4 } ?? b.pal.ink; b.shape(.burst, b.square(b.W / 2, y, b.u * 0.36), badge, points: 14, amount: 0.3); b.put(Board.Item(text: "VS", font: b.look.head, size: b.u * 0.15, color: b.read(badge), name: "VS"), b.square(b.W / 2, y, b.u * 0.22)); b.rect(b.r(0, 0.8, 1, 1), b.pal.ink); b.put(loud(b, b.pal.ink, 0.13, 1), b.r(0.04, 0.82, 0.96, 0.98))
    }
    static func thumbNumber(_ b: inout Board) {
        let g = b.pal.paper, c = b.pal.pop; b.rect(b.r(0, 0, 0.36, 1), c); b.put(b.big(c, 0.8).with { $0.color = b.read(c); $0.lines = 1 }, b.r(0.02, 0.08, 0.34, 0.92)); b.stack(b.r(0.4, 0.08, 0.72, 0.92), .left, .middle, [b.kicker(g, 0.042), loud(b, g, 0.2, 4), b.small(b.w.cta, g, 0.044)]); b.thing(b.r(0.72, 0.08, 0.98, 1.01), on: g)
    }
    static func thumbZoom(_ b: inout Board) {
        let g = b.pal.ink, c = b.accent(g), d = b.H * 0.84, x = b.W * 0.73; b.back = .color(g); b.shape(.dots, b.all, b.read(g), points: 16, amount: 0.04, opacity: 0.16); b.photo(b.square(x, b.H / 2, d), on: g, frame: .circle, border: c, borderWidth: 0.025); b.shape(.arrow, CGRect(x: x - d * 0.9, y: b.H * 0.7, width: b.u * 0.34, height: b.u * 0.19), c, turn: -24); b.stack(CGRect(x: b.m, y: b.m, width: x - d * 0.56 - b.m, height: b.H * 0.62), .left, .top, [b.kicker(g, 0.045), loud(b, g, 0.24, 3)])
    }
    static func thumbBlocks(_ b: inout Board) {
        let c = b.pal.pop, words = b.w.title.split(separator: " ").map(String.init), cut = (words.count + 1) / 2, rows = [words.prefix(cut).joined(separator: " "), words.dropFirst(cut).joined(separator: " ")].filter { !$0.isEmpty }, h = b.H * 0.22, view = b.w.scenes.first.flatMap(ArtScene.init(rawValue:)) != nil; b.back = .color(b.deep); if view { b.photo(b.all); b.rect(b.all, b.deep, opacity: 0.25) } else { b.sidePhoto(b.deep, from: 0.42) }
        for (n, r) in rows.enumerated() { let back = n % 2 == 0 ? b.pal.ink : c, back2 = n % 2 == 0 && b.pal.ink.far(c) < 0.25 ? b.pal.paper : back, i = loud(b, back2, 0.17, 1).saying(r), f = b.fit(i, width: b.W * (view ? 0.78 : 0.5)), w = f.size.width + b.u * 0.05, y = b.H * 0.42 + Double(n) * h * 1.04; b.rect(CGRect(x: b.m, y: y, width: w, height: h), back2, turn: n == 0 ? -2 : 1.2); b.put(i, CGRect(x: b.m + b.u * 0.03, y: y, width: w - b.u * 0.06, height: h), .left); b.layers[b.layers.count - 1].rotation = (n == 0 ? -2 : 1.2) * .pi / 180 }; b.put(b.small(b.w.kicker, c, 0.05).with { $0.back = b.patch(b.deep); $0.color = b.read(b.patch(b.deep)) }, CGRect(x: b.m, y: b.m, width: b.W * 0.5, height: b.u * 0.12), .left)
    }
    static func thumbSlant(_ b: inout Board) {
        let g = b.pal.paper, c = b.pal.pop, n = b.layers.count + 1; b.photo(b.r(0.42, 0, 1, 1)); b.rect(CGRect(x: -b.W * 0.24, y: -b.H * 0.3, width: b.W * 0.78, height: b.H * 1.6), c); b.rect(CGRect(x: -b.W * 0.27, y: -b.H * 0.3, width: b.W * 0.78, height: b.H * 1.6), g); b.tilt(from: n, 9, around: CGPoint(x: b.W * 0.2, y: b.H / 2)); b.stack(CGRect(x: b.m, y: b.m, width: b.W * 0.42, height: b.H - b.m * 2), .left, .middle, [b.kicker(g, 0.044), loud(b, g, 0.23, 4), b.small(b.w.cta, g, 0.044)])
    }
}
