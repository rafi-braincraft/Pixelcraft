import CoreGraphics
import Foundation

/// Designs around one thing, cut out of its photo.
nonisolated extension Layouts {
    /// Words on one side and the thing on the other, for wide canvases.
    private static func beside(_ b: inout Board, _ g: RGBA, _ x: Double, _ items: [Board.Item]) { b.stack(CGRect(x: b.m, y: b.m, width: b.W * x - b.m * 1.4, height: b.H - b.m * 2), .left, .middle, items) }

    static func spot(_ b: inout Board) {
        let p = b.pal.paper, c = b.pal.soft, s = b.safe
        if b.wide { let d = b.H * 0.84, x = b.W * 0.74; b.shape(.circle, b.square(x, b.H / 2, d), c); b.thing(b.square(x, b.H / 2, d * 0.78), on: c); beside(&b, p, 0.5, [b.kicker(p), b.title(p, 0.14), b.sub(p), b.pill(p)]); return }
        let d = min(b.W * 0.82, b.H * 0.55), y = b.H * (b.story ? 0.49 : 0.52); b.shape(.circle, b.square(b.W / 2, y, d), c); b.thing(b.square(b.W / 2, y, d * 0.74), on: c)
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: y - d / 2 - s.minY + b.u * 0.02), .centre, .middle, [b.kicker(p), b.title(p, 0.11, 2)]); b.stack(CGRect(x: s.minX, y: y + d / 2 + b.u * 0.03, width: s.width, height: s.maxY - y - d / 2 - b.u * 0.03), .centre, .middle, [b.sub(p, 0.034, 2), b.pill(p)])
    }
    static func bigWord(_ b: inout Board) {
        let g = b.pal.pop, s = b.safe, y = b.H * (b.story ? 0.17 : 0.1)
        b.back = .color(g); let t = b.stack(CGRect(x: s.minX, y: y, width: s.width, height: b.H * 0.3), .centre, .top, [b.title(g, 0.42, 2).tinted(b.accent(g))])
        // It stands in front of the word, but leaves it readable.
        let top = t.maxY - min(t.height * (b.layers[b.layers.count - 1].text?.text.contains("\n") == true ? 0.08 : 0.16), b.u * 0.045), low = b.H * (b.story ? 0.76 : 0.78); b.thing(CGRect(x: b.W * 0.14, y: top, width: b.W * 0.72, height: low - top), on: g)
        b.put(b.kicker(g), CGRect(x: s.minX, y: s.minY - b.u * 0.02, width: s.width, height: y - s.minY)); b.stack(CGRect(x: s.minX, y: low + b.u * 0.045, width: s.width, height: s.maxY - low - b.u * 0.045), .centre, .middle, [b.sub(g, 0.036, 2), b.pill(g)])
    }
    static func twoTone(_ b: inout Board) {
        let p = b.pal.paper, c = b.pal.pop, s = b.safe
        if b.wide { b.rect(b.r(0.52, 0, 1, 1), c); b.thing(b.r(0.36, 0.14, 0.76, 0.9), on: c); b.stack(CGRect(x: b.m, y: b.m, width: b.W * 0.33 - b.m * 0.6, height: b.H - b.m * 2), .left, .middle, [b.kicker(p), b.title(p, 0.11, 4), b.pill(p)]); b.stack(b.r(0.77, 0.12, 0.965, 0.88), .left, .middle, [b.big(c, 0.13).with { $0.lines = 2 }, b.sub(c, 0.032, 7)]); return }
        let cut = 0.5, h = b.H * (b.story ? 0.34 : 0.42); b.rect(b.r(0, 0, 1, cut), c); b.thing(CGRect(x: b.W * 0.12, y: b.H * 0.52 - h * 0.44, width: b.W * 0.76, height: h), on: c)
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.52 - h * 0.44 - s.minY - b.u * 0.05), .centre, .middle, [b.kicker(c), b.title(c, 0.12, 2)]); let y = b.H * 0.52 + h * 0.56 + b.u * 0.05; b.stack(CGRect(x: s.minX, y: y, width: s.width, height: s.maxY - y), .centre, .middle, [b.sub(p, 0.036, 2), b.pill(p)])
    }
    static func price(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.soft, c = b.patch(g), s = b.safe
        b.back = .color(g)
        if b.wide { b.shape(.blob, b.r(0.46, 0.06, 0.98, 0.96), b.flip ? b.pal.soft : b.pal.paper, points: 7, seed: 5 + b.turn % 7); b.thing(b.r(0.5, 0.14, 0.88, 0.9), on: g); b.badge(b.W * 0.89, b.H * 0.25, b.u * 0.34, c, turn: 9); beside(&b, g, 0.47, [b.kicker(g), b.title(g, 0.13), b.sub(g), b.pill(g)]); return }
        let top = b.H * (b.story ? 0.32 : 0.31), low = b.H * (b.story ? 0.74 : b.ratio > 0.9 ? 0.75 : 0.79); b.shape(.blob, CGRect(x: b.W * 0.06, y: top - b.u * 0.02, width: b.W * 0.88, height: low - top + b.u * 0.06), b.flip ? b.pal.soft : b.pal.paper, points: 7, seed: 5 + b.turn % 7); b.thing(CGRect(x: b.W * 0.14, y: top + b.u * 0.04, width: b.W * 0.64, height: low - top - b.u * 0.05), on: g); b.badge(b.W * 0.8, top + b.u * 0.12, b.u * 0.3, c, turn: 10)
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: top - s.minY - b.u * 0.05), .left, .middle, [b.kicker(g), b.title(g, 0.12, 2)]); b.stack(CGRect(x: s.minX, y: low + b.u * 0.06, width: s.width, height: s.maxY - low - b.u * 0.06), .left, .middle, [b.sub(g, 0.036, 2), b.pill(g)])
    }
    static func niche(_ b: inout Board) {
        let g = b.pal.soft, inner = b.flip ? b.pal.pop : b.pal.paper, s = b.safe, w = b.W * 0.64, top = b.H * (b.story ? 0.3 : 0.27), low = b.H * (b.story ? 0.76 : 0.8), box = CGRect(x: b.W / 2 - w / 2, y: top, width: w, height: low - top)
        b.back = .color(g); b.shape(.arch, box, .gradient(GradientFill(colors: [inner.mixed(.black, 0.08), inner], angle: 90))); b.shape(.half, CGRect(x: b.W / 2 - w * 0.42, y: low - b.u * 0.1, width: w * 0.84, height: b.u * 0.1), inner.mixed(b.flip ? .black : g, 0.25)); b.thing(CGRect(x: box.minX + w * 0.12, y: top + w * 0.2, width: w * 0.76, height: low - top - w * 0.2 - b.u * 0.085), on: inner)
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: top - s.minY - b.u * 0.05), .centre, .middle, [b.kicker(g), b.title(g, 0.105, 2)]); b.stack(CGRect(x: s.minX, y: low + b.u * 0.045, width: s.width, height: s.maxY - low - b.u * 0.045), .centre, .middle, [b.sub(g, 0.034, 2), b.pill(g)])
    }
    static func rays(_ b: inout Board) {
        let g = b.pal.pop, s = b.safe, on = b.read(g), light = b.pal.paper.far(g) > 0.35 ? b.pal.paper : b.pal.soft
        b.back = .color(g); let cx = b.wide ? b.W * 0.72 : b.W / 2, cy = b.wide ? b.H / 2 : b.H * 0.56; b.shape(.rays, b.square(cx, cy, hypot(b.W, b.H) * 1.5), light, points: 11, opacity: 0.2)
        if b.wide { b.thing(b.r(0.52, 0.12, 0.92, 0.9), on: g, outline: .white); if !b.w.big.isEmpty { b.badge(b.W * 0.89, b.H * 0.24, b.u * 0.32, light, turn: 10) }; beside(&b, g, 0.53, [b.kicker(g).tinted(on), b.title(g, 0.17), b.sub(g), b.pill(g)]); return }
        let low = b.H * (b.story ? 0.74 : b.ratio > 0.9 ? 0.74 : 0.78), t = b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.3 - (b.story ? 0 : s.minY * 0.4)), .centre, .top, [b.kicker(g).tinted(on), b.title(g, 0.17, 2)]); b.thing(CGRect(x: b.W * 0.14, y: t.maxY + b.u * 0.05, width: b.W * 0.72, height: low - t.maxY - b.u * 0.05), on: g, turn: -4, outline: .white, floor: false)
        if !b.w.big.isEmpty { b.badge(b.W * 0.81, low - b.u * 0.04, b.u * 0.28, light, turn: 10) }; b.stack(CGRect(x: s.minX, y: low + b.u * 0.07, width: s.width * (b.w.big.isEmpty ? 1 : 0.72), height: s.maxY - low - b.u * 0.07), b.w.big.isEmpty ? .centre : .left, .middle, [b.sub(g, 0.036, 2), b.pill(g)])
    }
    static func points(_ b: inout Board) {
        let p = b.pal.paper, c = b.pal.soft, s = b.safe, rows = Array(b.w.items.prefix(4))
        if b.wide { b.rect(b.r(0.6, 0, 1, 1), c); b.thing(b.r(0.62, 0.14, 0.97, 0.88), on: c); let t = b.stack(CGRect(x: b.m, y: b.m, width: b.W * 0.5, height: b.H * 0.34), .left, .top, [b.kicker(p), b.title(p, 0.11, 2)]); b.list(CGRect(x: b.m, y: t.maxY + b.u * 0.05, width: b.W * 0.5, height: b.H - b.m - t.maxY - b.u * 0.05), rows, on: p, size: 0.042); return }
        let top = b.H * (b.story ? 0.27 : 0.27), low = b.H * (b.story ? 0.6 : 0.62); b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: top - s.minY - b.u * 0.05), .left, .middle, [b.kicker(p), b.title(p, 0.105, 2)])
        b.rect(CGRect(x: s.minX, y: top, width: s.width, height: low - top), c, corner: b.u * 0.05); b.thing(CGRect(x: s.minX + s.width * 0.14, y: top + b.u * 0.05, width: s.width * 0.72, height: low - top - b.u * 0.1), on: c); b.list(CGRect(x: s.minX, y: low + b.u * 0.05, width: s.width, height: s.maxY - low - b.u * 0.05), rows, on: p)
    }
    static func notes(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.soft, s = b.safe, rows = Array(b.w.items.prefix(4)), y = b.H * (b.story ? 0.53 : 0.56), h = b.H * (b.story ? 0.36 : 0.46), c = b.accent(g)
        b.back = .color(g); b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: y - h / 2 - s.minY - b.u * 0.05), .centre, .middle, [b.kicker(g), b.title(g, 0.1, 2)])
        b.outline(b.square(b.W / 2, y, min(h * 1.02, b.W * 0.5)), c.faded(0.5), b.u * 0.003, kind: .circle); b.thing(CGRect(x: b.W * 0.31, y: y - h * 0.42, width: b.W * 0.38, height: h * 0.84), on: g, floor: false)
        for (n, t) in rows.enumerated() {
            let left = n % 2 == 0, dy = (n < 2 ? -0.27 : 0.27) * h, w = b.W * 0.225, x = left ? s.minX : s.maxX - w, edge = left ? x + w : x, tip = b.W * (left ? 0.375 : 0.625)
            b.rule(min(edge, tip), y + dy, abs(tip - edge), c); b.shape(.circle, b.square(tip, y + dy + b.u * 0.0015, b.u * 0.022), c); b.put(b.small(t, g, 0.032).with { $0.lines = 3 }, CGRect(x: x, y: y + dy - b.u * 0.17, width: w - b.u * 0.012, height: b.u * 0.15), left ? .left : .right, .bottom)
        }
        b.stack(CGRect(x: s.minX, y: y + h / 2 + b.u * 0.03, width: s.width, height: s.maxY - y - h / 2 - b.u * 0.03), .centre, .middle, [b.sub(g, 0.034, 2), b.pill(g)])
    }
    static func sticker(_ b: inout Board) {
        let g = b.pal.soft, c = b.patch(g), s = b.safe
        b.back = .color(g); b.shape(.dots, b.all, g.mixed(g.luminance > 0.4 ? .white : b.read(g), g.luminance > 0.4 ? 0.42 : 0.1), points: 11, amount: 0.12)
        let x = b.wide ? b.W * 0.74 : b.W / 2, y = b.wide ? b.H / 2 : b.H * (b.story ? 0.45 : 0.47), d = b.wide ? b.H * 0.8 : min(b.W * 0.62, b.H * 0.47)
        for (dx, dy, q) in [(-0.56, -0.4, 0.17), (0.56, -0.24, 0.1), (0.5, 0.44, 0.15), (-0.5, 0.36, 0.08)] { b.shape(.sparkle, b.square(x + d * dx * (b.wide ? 0.86 : 1), y + d * dy, d * q), c) }
        b.thing(b.square(x, y, d), on: g, turn: b.flip ? -8 : 7, outline: .white, floor: false)
        if b.wide { beside(&b, g, 0.5, [b.kicker(g), b.title(g, 0.15), b.sub(g), b.pill(g)]); return }
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: y - d * 0.54 - s.minY), .centre, .middle, [b.kicker(g), b.title(g, 0.125, 2)]); b.stack(CGRect(x: s.minX, y: y + d * 0.56, width: s.width, height: s.maxY - y - d * 0.56), .centre, .middle, [b.sub(g, 0.036, 2), b.pill(g)])
    }
    static func inStudio(_ b: inout Board) {
        let name = TemplateArt.studio(near: b.pal.soft, b.turn, arch: false), set = StudioSet.all.first { $0.name == name }!, g = set.a, s = b.safe, podium = set.kind == .podium, floor = b.H * (podium ? 0.805 : 0.8)
        // On a podium there is no room below: everything is said above.
        b.studio(name); let t = b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * (podium ? 0.32 : 0.27)), .centre, .top, [b.kicker(g), b.title(g, 0.12, 2)] + (podium ? [b.sub(g, 0.032, 2)] : [])), h = min(floor - t.maxY - b.u * 0.07, b.u * 0.66)
        b.thing(CGRect(x: b.W / 2 - b.u * 0.3, y: floor - h, width: b.u * 0.6, height: h), on: g); b.layers[b.layers.count - 1].shadow = ShadowStyle(mode: .soft3D)
        let room = CGRect(x: s.minX, y: floor + b.u * 0.05, width: s.width, height: s.maxY - floor - b.u * 0.05); if !podium { b.stack(room, .centre, .bottom, room.height > b.u * 0.13 ? [b.sub(set.b, 0.032, 2), b.pill(set.b, 0.03)] : [b.sub(set.b, 0.032, 2)]) }
    }
    static func rising(_ b: inout Board) {
        let g = b.pal.pop, s = b.safe
        b.back = .gradient(GradientFill(colors: [g, g.mixed(.black, 0.18)], angle: 90)); let t = b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * (b.story ? 0.36 : 0.42)), .left, .top, [b.kicker(g), b.title(g, 0.15, 2), b.sub(g, 0.036, 2), b.pill(g)])
        let y = t.maxY + b.u * 0.07, room = b.H * 1.07 - y, shape = b.w.things.first.flatMap(ArtThing.init(rawValue:))?.size ?? CGSize(width: 1, height: 1), tall = min(room, b.W * 0.8 * shape.height / shape.width), light = b.pal.paper.far(g) > 0.3 ? b.pal.paper : b.pal.soft
        // What is wide and flat would lie at the very bottom: it gets the middle of the free room instead.
        if tall < room * 0.6 { let c = y + (b.H - y) * 0.5; b.shape(.circle, b.square(b.W / 2, c, min(b.W * 0.86, b.H - y - b.u * 0.1)), light, opacity: 0.16); b.thing(CGRect(x: b.W * 0.1, y: c - tall / 2, width: b.W * 0.8, height: tall), on: g) }
        else { b.shape(.circle, b.square(b.W * 0.55, b.H * 1.02, b.W * 1.08), light, opacity: 0.16); b.thing(CGRect(x: b.W * 0.1, y: y, width: b.W * 0.8, height: room), on: g) }
    }
    static func lineUp(_ b: inout Board) {
        let g = b.pal.paper, s = b.safe, gap = b.u * 0.025, w = (s.width - gap * 2) / 3, y = b.H * (b.wide ? 0.36 : b.story ? 0.33 : 0.32), low = b.H * (b.wide ? 0.94 : b.story ? 0.72 : b.ratio > 0.9 ? 0.77 : 0.8), names = b.w.items, tone = [b.pal.soft, b.pal.pop, b.pal.soft]
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: y - s.minY - b.u * 0.05), b.wide ? .left : .centre, .middle, [b.kicker(g), b.title(g, 0.115, 2)])
        for i in 0..<3 { let box = CGRect(x: s.minX + Double(i) * (w + gap), y: y, width: w, height: low - y), c = tone[i]; b.rect(box, c, corner: b.u * 0.035); b.thing(CGRect(x: box.minX + w * 0.12, y: box.minY + b.u * 0.05, width: w * 0.76, height: box.height - b.u * (names.isEmpty ? 0.1 : 0.19)), i, on: c); if !names.isEmpty { b.put(b.small(names[i % names.count], c, 0.032).with { $0.lines = 2 }, CGRect(x: box.minX + w * 0.07, y: box.maxY - b.u * 0.12, width: w * 0.86, height: b.u * 0.095)) } }
        if !b.wide { b.stack(CGRect(x: s.minX, y: low + b.u * 0.045, width: s.width, height: s.maxY - low - b.u * 0.045), .centre, .middle, [b.sub(g, 0.034, 2), b.pill(g)]) }
    }
    static func stripes(_ b: inout Board) {
        let g = b.pal.pop, p = b.pal.paper.far(g) > 0.25 ? b.pal.paper : b.pal.soft, box = b.all.insetBy(dx: b.u * 0.09, dy: b.story ? b.H * 0.1 : b.u * 0.09)
        b.back = .color(p.mixed(g, 0.12)); b.shape(.stripes, b.all, g, points: 7); b.rect(box, p, corner: b.u * 0.03, shadow: true); let i = box.insetBy(dx: b.u * 0.06, dy: b.u * 0.06)
        if b.wide { b.thing(CGRect(x: i.midX + i.width * 0.04, y: i.minY, width: i.width * 0.46, height: i.height), on: p); b.stack(CGRect(x: i.minX, y: i.minY, width: i.width * 0.5, height: i.height), .left, .middle, [b.kicker(p), b.title(p, 0.12), b.sub(p), b.pill(p)]); return }
        let t = b.stack(CGRect(x: i.minX, y: i.minY, width: i.width, height: i.height * 0.3), .centre, .top, [b.kicker(p), b.title(p, 0.115, 2)]), low = i.minY + i.height * 0.76; b.thing(CGRect(x: i.minX + i.width * 0.1, y: t.maxY + b.u * 0.05, width: i.width * 0.8, height: low - t.maxY - b.u * 0.05), on: p); b.stack(CGRect(x: i.minX, y: low + b.u * 0.05, width: i.width, height: i.maxY - low - b.u * 0.05), .centre, .middle, [b.sub(p, 0.034, 2), b.pill(p)])
    }
    static func tag(_ b: inout Board) {
        let g = b.flip ? b.pal.pop : b.pal.soft, p = b.pal.paper.far(g) > 0.25 ? b.pal.paper : b.pal.ink, s = b.safe, n = b.layers.count
        b.back = .color(g); let w = b.wide ? b.H * 0.6 : b.W * 0.52, h = b.wide ? b.H * 0.78 : min(b.H * 0.5, w * 1.5), x = b.wide ? b.W * 0.25 : b.W * 0.32, y = b.wide ? b.H / 2 : s.minY + h / 2 + b.u * 0.06
        b.rule(x - b.u * 0.002, y - h * 0.44 - b.u * 0.5, b.u * 0.005, b.read(g).faded(0.6), b.u * 0.52); b.rect(CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h), p, corner: b.u * 0.05, shadow: true); b.shape(.circle, b.square(x, y - h * 0.41, b.u * 0.05), g)
        b.stack(CGRect(x: x - w * 0.41, y: y - h * 0.31, width: w * 0.82, height: h * 0.72), .centre, .middle, [b.kicker(p, 0.024), b.big(p, 0.2).with { $0.lines = 2 }, b.small(b.w.cta, p, 0.03)]); b.tilt(from: n, -7, around: CGPoint(x: x, y: y - h / 2))
        if b.wide { b.thing(b.r(0.44, 0.08, 0.72, 0.6), on: g); b.stack(b.r(0.5, 0.64, 0.95, 0.93), .left, .middle, [b.title(g, 0.11, 2), b.sub(g, 0.034, 2)]) } else { let low = b.H * (b.story ? 0.72 : 0.71); b.thing(CGRect(x: b.W * 0.46, y: low - b.H * 0.36, width: b.W * 0.48, height: b.H * 0.36), on: g); b.stack(CGRect(x: s.minX, y: low + b.u * 0.05, width: s.width, height: s.maxY - low - b.u * 0.05), .left, .middle, [b.title(g, 0.12, 2), b.sub(g, 0.036, 2)]) }
    }
    static func editorial(_ b: inout Board) {
        let p = b.pal.paper, s = b.safe, line = b.read(p).faded(0.35), y1 = s.minY + b.u * 0.06, y2 = b.H * (b.story ? 0.66 : 0.68)
        b.put(b.brand(p, 0.026), CGRect(x: s.minX, y: s.minY, width: s.width / 2, height: b.u * 0.035), .left); b.put(b.kicker(p, 0.022), CGRect(x: s.midX, y: s.minY, width: s.width / 2, height: b.u * 0.035), .right); b.rule(s.minX, y1, s.width, line); b.rule(s.minX, y2, s.width, line)
        b.rect(CGRect(x: s.minX + s.width * 0.3, y: y1 + b.u * 0.04, width: s.width * 0.7, height: y2 - y1 - b.u * 0.08), b.pal.soft); b.thing(CGRect(x: s.minX + s.width * 0.36, y: y1 + b.u * 0.08, width: s.width * 0.58, height: y2 - y1 - b.u * 0.15), on: b.pal.soft)
        for (n, t) in b.w.items.prefix(4).enumerated() { b.put(b.small(t, p, 0.026).with { $0.lines = 3 }, CGRect(x: s.minX, y: y1 + b.u * 0.05 + Double(n) * b.u * 0.12, width: s.width * 0.26, height: b.u * 0.1), .left, .top) }
        b.stack(CGRect(x: s.minX, y: y2 + b.u * 0.045, width: s.width * 0.6, height: s.maxY - y2 - b.u * 0.045), .left, .top, [b.title(p, 0.12, 3)]); b.stack(CGRect(x: s.minX + s.width * 0.66, y: y2 + b.u * 0.045, width: s.width * 0.34, height: s.maxY - y2 - b.u * 0.045), .left, .top, [b.sub(p, 0.028, 7), b.pill(p, 0.026)])
    }
    static func halo(_ b: inout Board) {
        let g = b.deep, s = b.safe, c = b.accent(g), x = b.wide ? b.W * 0.72 : b.W / 2, y = b.wide ? b.H / 2 : b.H * (b.story ? 0.47 : 0.5), d = b.wide ? b.H * 0.8 : min(b.W * 0.7, b.H * 0.5)
        b.back = .gradient(GradientFill(colors: [g.mixed(c, 0.06), g], angle: 90)); b.shape(.circle, b.square(x, y, d * 0.94), c.mixed(g, 0.4), opacity: 0.55); b.layers[b.layers.count - 1].blur = BlurStyle(kind: .gaussian, radius: 0.1); b.outline(b.square(x, y, d), c, b.u * 0.006, kind: .circle); b.outline(b.square(x, y, d * 1.1), c.faded(0.35), b.u * 0.003, kind: .circle); b.thing(b.square(x, y, d * 0.72), on: g, floor: false, reflect: false)
        if b.wide { beside(&b, g, 0.48, [b.kicker(g), b.title(g, 0.13), b.sub(g), b.pill(g)]); return }
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: y - d * 0.55 - s.minY - b.u * 0.03), .centre, .middle, [b.kicker(g), b.title(g, 0.11, 2)]); b.stack(CGRect(x: s.minX, y: y + d * 0.55 + b.u * 0.03, width: s.width, height: s.maxY - y - d * 0.55 - b.u * 0.03), .centre, .middle, [b.sub(g, 0.034, 2), b.pill(g)])
    }
    static func bento(_ b: inout Board) {
        let g = b.pal.paper, a = b.pal.soft, c = b.pal.pop, k = b.u * 0.024, s = b.story ? b.all.insetBy(dx: b.u * 0.05, dy: b.H * 0.08) : b.all.insetBy(dx: b.u * 0.05, dy: b.u * 0.05), round = b.u * 0.045, dark = b.pal.ink
        func tile(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: s.minX + x * s.width + (x > 0 ? k / 2 : 0), y: s.minY + y * s.height + (y > 0 ? k / 2 : 0), width: w * s.width - (x > 0 ? k / 2 : 0) - (x + w < 0.999 ? k / 2 : 0), height: h * s.height - (y > 0 ? k / 2 : 0) - (y + h < 0.999 ? k / 2 : 0)) }
        let (hero, head, number, text) = b.wide ? (tile(0.36, 0, 0.36, 1), tile(0, 0, 0.36, 0.62), tile(0.72, 0, 0.28, 0.5), tile(0.72, 0.5, 0.28, 0.5)) : (tile(0, 0.3, 0.62, 0.45), tile(0, 0, 1, 0.3), tile(0.62, 0.3, 0.38, 0.45), tile(0, 0.75, 1, 0.25)), pad = b.u * 0.045
        for (r, f) in [(hero, a), (head, dark), (number, c), (text, a.mixed(g, 0.5))] { b.rect(r, f, corner: round) }
        b.thing(hero.insetBy(dx: pad, dy: pad), on: a); b.stack(head.insetBy(dx: pad, dy: pad), .left, .middle, [b.kicker(dark, 0.026), b.title(dark, 0.115, 3)]); b.stack(number.insetBy(dx: pad * 0.8, dy: pad), .centre, .middle, [b.big(c, 0.2).with { $0.lines = 2 }, b.small(b.w.cta, c, 0.028).with { $0.lines = 2 }])
        b.stack(text.insetBy(dx: pad, dy: pad * 0.8), .left, .middle, [b.sub(a.mixed(g, 0.5), 0.036, b.wide ? 6 : 3), b.site(a.mixed(g, 0.5))]); if b.wide { let low = tile(0, 0.62, 0.36, 0.38); b.rect(low, c.mixed(a, 0.5), corner: round); b.photo(low, on: a, corner: round) }
    }
    static func shelf(_ b: inout Board) {
        let g = b.pal.paper, c = b.pal.soft, s = b.safe, y = b.H * (b.story ? 0.6 : 0.62), h = b.u * 0.045
        b.back = .gradient(GradientFill(colors: [g, g.mixed(c, 0.7)], angle: 90)); let t = b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.25), .left, .top, [b.kicker(g), b.title(g, 0.115, 2)]), top = t.maxY + b.u * 0.06, w = s.width / 3
        for i in 0..<3 { let k = [0.8, 1, 0.72][i]; b.thing(CGRect(x: s.minX + Double(i) * w + w * 0.06, y: y - (y - top) * k, width: w * 0.88, height: (y - top) * k), i, on: g) }
        b.rect(CGRect(x: s.minX * 0.5, y: y, width: b.W - s.minX, height: h), b.pal.pop.mixed(g, 0.1), corner: h * 0.2, shadow: true); b.stack(CGRect(x: s.minX, y: y + h + b.u * 0.07, width: s.width, height: s.maxY - y - h - b.u * 0.07), .left, .middle, [b.sub(g.mixed(c, 0.6), 0.038, 3), b.pill(g.mixed(c, 0.6))])
    }
}
