import CoreGraphics
import Foundation

/// Designs around photos that fill a place.
nonisolated extension Layouts {
    static func fullLow(_ b: inout Board) {
        let d = b.deep, s = b.safe, low = b.wide ? 0.1 : 0.4
        b.back = .color(d); let n = b.layers.count, view = b.w.scenes.first.flatMap(ArtScene.init(rawValue:)) != nil
        let words = b.stack(CGRect(x: s.minX, y: b.H * low, width: s.width * (view && b.wide ? 0.66 : b.wide ? 0.5 : 1), height: s.maxY - b.H * low), .left, .bottom, [b.kicker(d).tinted(b.pale), b.title(d, 0.135).tinted(b.pale), b.sub(d).tinted(b.pale), b.pill(d)])
        // The shade reaches as far up as the words do.
        let y = max(words.minY - b.H * 0.24, 0), over = CGRect(x: 0, y: y, width: b.W, height: b.H - y)
        if view { b.photo(b.all); b.fade(over, d, 0.96) } else if b.wide { b.sidePhoto(d) } else {
            // A face or a single thing is shown above the words.
            let low = min(words.minY + b.H * 0.16, b.H); b.photo(CGRect(x: 0, y: 0, width: b.W, height: low)); b.fade(CGRect(x: 0, y: y, width: b.W, height: low - y), d, 1); b.rect(CGRect(x: 0, y: low - 8, width: b.W, height: 24), d)
        }
        let picture = b.layers.suffix(view || b.wide ? 2 : 3); b.layers.removeLast(picture.count); b.layers.insert(contentsOf: picture, at: n)
    }
    static func fullCentre(_ b: inout Board) {
        let d = b.deep, f = b.all.insetBy(dx: b.m * 0.7, dy: b.m * 0.7), pale = b.pale
        b.back = .color(d); b.photo(b.all, calm: true); b.rect(b.all, d, opacity: 0.56); b.outline(f, pale.faded(0.85), b.u * 0.004)
        b.stack(b.safe.insetBy(dx: b.m * 0.7, dy: b.m), .centre, .middle, [b.kicker(d).tinted(pale), b.title(d, 0.13).tinted(pale), b.sub(d).tinted(pale), b.pill(d)])
        b.stack(b.safe.insetBy(dx: b.m, dy: b.m * 0.4), .centre, .bottom, [b.site(d).tinted(pale)])
    }
    static func topPhoto(_ b: inout Board) {
        let p = b.pal.paper, s = b.safe, cut = b.story ? 0.56 : 0.54
        if b.flip { b.photo(b.r(0, 0, 1, cut)) } else { let k = b.m * 0.6; b.photo(CGRect(x: k, y: k, width: b.W - k * 2, height: b.H * cut - k), corner: b.u * 0.05) }
        b.stack(CGRect(x: s.minX, y: b.H * cut + b.m * 0.9, width: s.width, height: s.maxY - b.H * cut - b.m * 0.9), .left, b.story ? .top : .middle, [b.kicker(p), b.title(p, 0.115, 2), b.sub(p, 0.034, 3), b.pill(p)])
    }
    static func lowPhoto(_ b: inout Board) {
        let p = b.pal.paper, s = b.safe, cut = 0.46
        b.photo(CGRect(x: s.minX, y: b.H * cut, width: s.width, height: b.H * (1 - cut) + b.u * 0.1), corner: b.u * 0.07)
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * cut - s.minY - b.m * 0.7), .centre, .middle, [b.kicker(p), b.title(p, 0.12, 2), b.sub(p, 0.034, 3), b.pill(p)])
    }
    static func split(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.pop, left = b.turn % 4 < 2, x = left ? 0.0 : 0.5
        b.back = .color(g); b.photo(b.r(x, 0, x + 0.5, 1), on: g)
        let box = b.r(left ? 0.5 : 0, 0, left ? 1 : 0.5, 1).insetBy(dx: b.m * 0.8, dy: b.m)
        b.stack(box, .left, .middle, [b.kicker(g), b.title(g, b.wide ? 0.13 : 0.095, 4), b.sub(g, 0.034, 5), b.pill(g)])
    }
    static func arch(_ b: inout Board) {
        let p = b.pal.paper, s = b.safe, w = b.W * 0.6, top = b.H * (b.story ? 0.27 : 0.3), h = b.H * (b.story ? 0.45 : 0.46), box = CGRect(x: b.W / 2 - w / 2, y: top, width: w, height: h)
        b.outline(box.insetBy(dx: -b.u * 0.028, dy: -b.u * 0.028).offsetBy(dx: 0, dy: b.u * 0.014), b.accent(p), b.u * 0.004, kind: .arch); b.photo(box, frame: .arch)
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: top - s.minY - b.u * 0.07), .centre, .middle, [b.kicker(p), b.title(p, 0.115, 2)])
        b.stack(CGRect(x: s.minX, y: box.maxY + b.u * 0.06, width: s.width, height: s.maxY - box.maxY - b.u * 0.06), .centre, .middle, [b.sub(p, 0.034, 2), b.pill(p)])
    }
    static func circle(_ b: inout Board) {
        let g = b.pal.soft
        b.back = .color(g)
        if b.wide {
            let d = b.H * 0.78, x = b.W - d * 0.58
            b.shape(.circle, b.square(x, b.H / 2, d * 1.14), b.patch(g)); b.photo(b.square(x, b.H / 2, d), on: g, frame: .circle)
            b.stack(CGRect(x: b.m, y: b.m, width: x - d * 0.62 - b.m, height: b.H - b.m * 2), .left, .middle, [b.kicker(g), b.title(g, 0.14), b.sub(g), b.pill(g)])
        } else {
            let d = b.W * 0.74, y = b.H * (b.story ? 0.34 : 0.33), s = b.safe
            b.shape(.circle, b.square(b.W / 2 + b.u * 0.035, y + b.u * 0.035, d), b.patch(g)); b.photo(b.square(b.W / 2, y, d), on: g, frame: .circle)
            b.stack(CGRect(x: s.minX, y: y + d / 2 + b.u * 0.09, width: s.width, height: s.maxY - y - d / 2 - b.u * 0.09), .centre, .middle, [b.kicker(g), b.title(g, 0.11, 2), b.sub(g, 0.034, 3), b.pill(g)])
        }
    }
    static func polaroid(_ b: inout Board) {
        let g = b.flip ? b.pal.soft : b.pal.pop, s = b.safe, c = RGBA(hex: "FFFEFA")!, w = b.wide ? b.H * 0.66 : b.W * (b.ratio > 0.9 ? 0.56 : 0.68), x = b.wide ? b.W - w * 0.78 : b.W / 2, y = b.wide ? b.H / 2 : b.H * (b.story ? 0.37 : 0.36), h = w * 1.16, a = b.flip ? -5.0 : 4
        b.back = .color(g)
        let n = b.layers.count
        b.rect(CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h), c, shadow: true); b.photo(CGRect(x: x - w * 0.44, y: y - h / 2 + w * 0.06, width: w * 0.88, height: w * 0.88), on: g)
        b.put(b.script(b.w.kicker.isEmpty ? "hello" : b.w.kicker.lowercased(), c, 0.055).with { $0.color = RGBA(hex: "2A2A2E")!; $0.lines = 1 }, CGRect(x: x - w * 0.42, y: y + h / 2 - w * 0.2, width: w * 0.84, height: w * 0.17))
        b.tape(x, y - h / 2, b.pal.ink.mixed(b.pal.soft, 0.5), 3); b.tilt(from: n, a, around: CGPoint(x: x, y: y))
        if b.wide { b.stack(CGRect(x: b.m, y: b.m, width: x - w * 0.62 - b.m, height: b.H - b.m * 2), .left, .middle, [b.title(g, 0.14), b.sub(g), b.pill(g)]) } else { b.stack(CGRect(x: s.minX, y: y + h * 0.56 + b.u * 0.05, width: s.width, height: s.maxY - y - h * 0.56 - b.u * 0.05), .centre, .middle, [b.title(g, 0.115, 2), b.sub(g, 0.034, 3), b.pill(g)]) }
    }
    static func card(_ b: inout Board) {
        let p = b.pal.paper, s = b.safe, h = b.H * (b.wide ? 0.7 : b.story ? 0.34 : 0.44), box = b.wide ? CGRect(x: b.m, y: (b.H - h) / 2, width: b.W * 0.44, height: h) : CGRect(x: s.minX, y: s.maxY - h, width: s.width, height: h)
        let view = b.w.scenes.first.flatMap(ArtScene.init(rawValue:)) != nil, g = b.pal.soft.far(p) > 0.08 ? b.pal.soft : b.pal.pop
        // A face or a single thing stays clear of the card.
        b.back = .color(g); b.photo(view ? b.all : b.wide ? b.r(0.36, 0, 1, 1) : CGRect(x: 0, y: 0, width: b.W, height: box.minY + b.u * 0.12)); b.rect(box, p, corner: b.u * 0.045, shadow: true)
        b.stack(box.insetBy(dx: b.u * 0.065, dy: b.u * 0.06), b.flip ? .left : .centre, .middle, [b.kicker(p, 0.028), b.title(p, 0.1, 3), b.sub(p, 0.032, 3), b.pill(p, 0.032)])
    }
    static func gallery(_ b: inout Board) {
        let p = b.pal.paper, k = b.m * 1.25, low = b.H * (b.story ? 0.72 : 0.74), top = b.story ? b.H * 0.12 : k
        b.photo(CGRect(x: k, y: top, width: b.W - k * 2, height: low - top))
        let left = CGRect(x: k, y: low + b.u * 0.05, width: (b.W - k * 2) * 0.6, height: b.safe.maxY - low - b.u * 0.05), right = CGRect(x: b.W * 0.68, y: left.minY, width: b.W - k - b.W * 0.68, height: left.height)
        b.stack(left, .left, .top, [b.title(p, 0.085, 3), b.kicker(p, 0.024).gapped(b.u * 0.035)]); b.stack(right, .right, .top, [b.sub(p, 0.026, 6)])
    }
    static func pair(_ b: inout Board) {
        let p = b.pal.paper, s = b.safe
        if b.wide {
            b.photo(b.r(0.5, 0.08, 0.76, 0.76), 0, corner: b.u * 0.03); b.photo(b.r(0.7, 0.32, 0.95, 0.93), 1, corner: b.u * 0.03, border: p, borderWidth: 0.03)
            b.stack(CGRect(x: s.minX, y: s.minY, width: b.W * 0.42 - s.minX, height: s.height), .left, .middle, [b.kicker(p), b.title(p, 0.13), b.sub(p), b.pill(p)])
        } else {
            let k = b.story ? 0.08 : 0.0
            b.shape(.circle, b.square(b.W * 0.86, b.H * (0.13 + k), b.u * 0.3), b.pal.soft)
            b.photo(CGRect(x: s.minX, y: b.H * (0.06 + k), width: b.W * 0.58, height: b.H * 0.44), 0, corner: b.u * 0.03); b.photo(CGRect(x: b.W * 0.47, y: b.H * (0.28 + k), width: s.maxX - b.W * 0.47, height: b.H * 0.33), 1, corner: b.u * 0.03, border: p, borderWidth: 0.04)
            b.stack(CGRect(x: s.minX, y: b.H * (0.655 + k), width: s.width, height: s.maxY - b.H * (0.655 + k)), .left, .middle, [b.kicker(p), b.title(p, 0.105, 2), b.sub(p, 0.034, 2), b.pill(p)])
        }
    }
    static func strips(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.soft, s = b.safe, gap = b.u * 0.025, w = (s.width - gap * 2) / 3, h = b.H * 0.52, y = b.H * (b.story ? 0.13 : 0.08), step = b.H * 0.045
        b.back = .color(g)
        for i in 0..<3 { b.photo(CGRect(x: s.minX + Double(i) * (w + gap), y: y + (i == 1 ? step : 0), width: w, height: h), i, on: g, corner: w * (b.turn % 3 == 0 ? 0.5 : 0.1)) }
        let top = y + h + step + b.u * 0.07
        b.stack(CGRect(x: s.minX, y: top, width: s.width, height: s.maxY - top), .centre, .middle, [b.kicker(g), b.title(g, 0.105, 2), b.sub(g, 0.034, 2), b.pill(g)])
    }
    static func four(_ b: inout Board) {
        let g = b.pal.paper, gap = b.u * 0.02, w = (b.W - gap) / 2, h = (b.H - gap) / 2, d = b.u * 0.56
        for i in 0..<4 { b.photo(CGRect(x: Double(i % 2) * (w + gap), y: Double(i / 2) * (h + gap), width: w, height: h), i) }
        b.shape(.circle, b.square(b.W / 2, b.H / 2, d), g); b.outline(b.square(b.W / 2, b.H / 2, d * 0.92), b.accent(g), b.u * 0.004, kind: .circle)
        b.stack(b.square(b.W / 2, b.H / 2, d * 0.68), .centre, .middle, [b.kicker(g, 0.024), b.title(g, 0.09, 3), b.site(g, 0.022)])
    }
    static func magazine(_ b: inout Board) {
        let d = b.deep, s = b.safe, pale = b.pale
        b.back = .color(d); b.photo(b.all); b.fade(b.r(0, 0, 1, 0.4), d, 0.9, up: true); b.fade(b.r(0, 0.5, 1, 1), d, 0.9)
        let head = b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.22), .centre, .top, [b.title(d, 0.3, 1).tinted(pale)])
        b.rule(s.minX, head.maxY + b.u * 0.035, s.width, pale.faded(0.7)); b.put(b.kicker(d, 0.022).tinted(pale), CGRect(x: s.minX, y: head.maxY + b.u * 0.05, width: s.width * 0.6, height: b.u * 0.03), .left); b.put(b.site(d, 0.022).tinted(pale), CGRect(x: s.midX, y: head.maxY + b.u * 0.05, width: s.width / 2, height: b.u * 0.03), .right)
        let lines = b.w.items.prefix(3).map { b.small($0, d, 0.038).tinted(pale).with { $0.lines = 2; $0.gap = b.u * 0.034 } }
        b.stack(CGRect(x: s.minX, y: b.H * 0.6, width: s.width * 0.56, height: s.maxY - b.H * 0.6), .left, .bottom, lines.isEmpty ? [b.sub(d).tinted(pale)] : Array(lines))
        if !lines.isEmpty { b.stack(CGRect(x: s.minX + s.width * 0.62, y: b.H * 0.6, width: s.width * 0.38, height: s.maxY - b.H * 0.6), .right, .bottom, [b.sub(d, 0.028, 6).tinted(pale)]) }
    }
    static func blob(_ b: inout Board) {
        let p = b.pal.paper, s = b.safe, d = b.wide ? b.H * 0.84 : b.W * 0.8, x = b.wide ? b.W - d * 0.56 : b.W * 0.55, y = b.wide ? b.H / 2 : b.H * (b.story ? 0.35 : 0.33)
        b.shape(.blob, b.square(x + b.u * 0.05, y + b.u * 0.03, d * 1.1), b.pal.soft, points: 6, seed: 3 + b.turn % 9); b.photo(b.square(x, y, d), frame: .blob); b.shape(.circle, b.square(x - d * 0.47, y + d * 0.3, d * 0.17), b.patch(p)); b.shape(.ring, b.square(x + d * 0.44, y - d * 0.36, d * 0.13), b.accent(p))
        if b.wide { b.stack(CGRect(x: s.minX, y: s.minY, width: x - d * 0.6 - s.minX, height: s.height), .left, .middle, [b.kicker(p), b.title(p, 0.14), b.sub(p), b.pill(p)]) } else { b.stack(CGRect(x: s.minX, y: y + d * 0.55, width: s.width, height: s.maxY - y - d * 0.55), .left, .middle, [b.kicker(p), b.title(p, 0.11, 2), b.sub(p, 0.034, 3), b.pill(p)]) }
    }
    static func band(_ b: inout Board) {
        let d = b.deep, c = b.patch(d), s = b.safe, y = b.H * 0.67, h = b.u * 0.23, n: Int
        b.back = .color(d); b.photo(b.all); b.fade(b.r(0, 0.5, 1, 1), d, 0.9); n = b.layers.count
        b.rect(CGRect(x: -b.W * 0.15, y: y - h / 2, width: b.W * 1.3, height: h), c); b.put(b.title(c, 0.17, 1), CGRect(x: b.W * 0.07, y: y - h * 0.4, width: b.W * 0.86, height: h * 0.8)); b.tilt(from: n, b.flip ? -6 : 5, around: CGPoint(x: b.W / 2, y: y))
        b.stack(CGRect(x: s.minX, y: y + h * 0.85, width: s.width, height: s.maxY - y - h * 0.85), .centre, .middle, [b.sub(d, 0.036, 2).tinted(b.pale), b.site(d).tinted(b.pale)]); if !b.w.big.isEmpty { b.badge(b.W * 0.79, b.H * (b.story ? 0.19 : 0.17), b.u * 0.27, b.pal.paper.far(d) > 0.3 ? b.pal.paper : b.pal.pop, turn: 10) }
    }
    static func booth(_ b: inout Board) {
        let g = b.pal.soft, s = b.safe, w = b.wide ? b.H * 0.34 : b.W * 0.4, h = b.wide ? b.H * 0.94 : min(b.H * 0.78, w * 2.75), x = b.wide ? b.W * 0.8 : b.W * 0.72, n = b.layers.count + 1
        b.back = .color(g); b.shape(.dots, b.all, b.accent(g), points: 14, amount: 0.05, opacity: 0.14); b.rect(CGRect(x: x - w / 2, y: b.H / 2 - h / 2, width: w, height: h), RGBA(hex: "FFFEFA")!, shadow: true)
        let gap = w * 0.06, cell = (h - gap * 5) / 3.25; for i in 0..<3 { b.photo(CGRect(x: x - w / 2 + gap, y: b.H / 2 - h / 2 + gap + Double(i) * (cell + gap), width: w - gap * 2, height: cell), i, on: g) }
        b.put(b.script("yourbrand", RGBA.white, 0.034).with { $0.color = RGBA(hex: "2A2A2E")!; $0.lines = 1 }, CGRect(x: x - w * 0.42, y: b.H / 2 + h / 2 - cell * 0.25 - gap, width: w * 0.84, height: cell * 0.22)); b.tilt(from: n, 5, around: CGPoint(x: x, y: b.H / 2))
        b.stack(CGRect(x: s.minX, y: s.minY, width: x - w * 0.68 - s.minX, height: s.height), .left, .middle, [b.kicker(g), b.title(g, b.wide ? 0.13 : 0.1, 4), b.sub(g, 0.034, 6), b.pill(g)])
    }
    static func sideBar(_ b: inout Board) {
        let c = b.pal.pop, w = b.W * (b.wide ? 0.16 : 0.24), y = b.H / 2, n: Int
        b.back = .color(c); b.photo(CGRect(x: w, y: 0, width: b.W - w, height: b.H)); b.fade(CGRect(x: w, y: b.H * 0.55, width: b.W - w, height: b.H * 0.45), b.deep, 0.92); n = b.layers.count
        b.put(b.title(c, 0.2, 1), CGRect(x: w / 2 - b.safe.height / 2, y: y - w * 0.36, width: b.safe.height, height: w * 0.72)); b.tilt(from: n, -90, around: CGPoint(x: w / 2, y: y))
        b.stack(CGRect(x: w + b.m * 0.8, y: b.H * 0.5, width: b.W - w - b.m * 1.6, height: b.safe.maxY - b.H * 0.5), .left, .bottom, [b.kicker(b.deep).tinted(b.pale), b.sub(b.deep, 0.042, 4).tinted(b.pale), b.pill(b.deep)])
    }
    static func beforeAfter(_ b: inout Board) {
        let p = b.pal.paper, s = b.safe, top = b.story ? 0.27 : 0.25, y = b.H * top, h = b.H * (b.story ? 0.5 : 0.55), names = b.w.items.count > 1 ? b.w.items : ["Before", "After"], gap = b.u * 0.012
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: y - s.minY - b.u * 0.05), .centre, .middle, [b.kicker(p), b.title(p, 0.105, 2)])
        for i in 0..<2 { let box = CGRect(x: i == 0 ? 0 : b.W / 2 + gap / 2, y: y, width: b.W / 2 - gap / 2, height: h); b.photo(box, i); b.put(b.small(names[i], i == 0 ? b.deep : b.pal.pop, 0.034).with { $0.back = i == 0 ? b.deep : b.pal.pop; $0.color = b.read(i == 0 ? b.deep : b.pal.pop) }, CGRect(x: box.minX, y: box.maxY - b.u * 0.13, width: box.width, height: b.u * 0.09)) }
        b.stack(CGRect(x: s.minX, y: y + h + b.u * 0.04, width: s.width, height: s.maxY - y - h - b.u * 0.04), .centre, .middle, [b.sub(p, 0.034, 2), b.site(p)])
    }
    static func block(_ b: inout Board) {
        let p = b.pal.paper, c = b.pal.pop, s = b.safe, y = b.H * (b.story ? 0.56 : b.wide ? 0.38 : 0.5), box = CGRect(x: 0, y: y, width: b.W * 0.8, height: b.H * (b.story ? 0.2 : 0.26))
        b.photo(CGRect(x: b.W * 0.16, y: 0, width: b.W * 0.84, height: b.H * (b.story ? 0.66 : b.wide ? 0.54 : 0.64))); b.rect(box, c); b.stack(CGRect(x: s.minX, y: box.minY + b.u * 0.05, width: box.maxX - s.minX - b.u * 0.05, height: box.height - b.u * 0.1), .left, .middle, [b.title(c, 0.13, 2)])
        b.stack(CGRect(x: s.minX, y: box.maxY + b.u * 0.05, width: s.width, height: s.maxY - box.maxY - b.u * 0.05), .left, .middle, [b.kicker(p), b.sub(p, 0.036, 3), b.pill(p)])
    }
    static func mosaic(_ b: inout Board) {
        let c = b.pal.pop, g = b.u * 0.018, across = 3.0, down = b.story ? 5.0 : b.ratio < 0.9 ? 4 : 3, w = (b.W - g * (across - 1)) / across, h = (b.H - g * (down - 1)) / down
        func cell(_ x: Double, _ y: Double, _ sx: Double = 1, _ sy: Double = 1) -> CGRect { CGRect(x: x * (w + g), y: y * (h + g), width: w * sx + g * (sx - 1), height: h * sy + g * (sy - 1)) }
        var n = 0; func add(_ r: CGRect) { b.photo(r, n); n += 1 }
        let text: CGRect
        if down == 3 { add(cell(0, 0)); add(cell(1, 0, 2)); add(cell(0, 1)); add(cell(0, 2, 2)); add(cell(2, 2)); text = cell(1, 1, 2) } else if down == 4 { add(cell(0, 0, 2)); add(cell(2, 0)); add(cell(0, 1)); add(cell(0, 2)); add(cell(0, 3)); add(cell(1, 3, 2)); text = cell(1, 1, 2, 2) } else { add(cell(0, 0, 2)); add(cell(2, 0)); add(cell(0, 1, 1)); add(cell(1, 1, 2)); add(cell(0, 4)); add(cell(1, 4, 2)); text = cell(0, 2, 3, 2) }
        b.rect(text, c); b.stack(text.insetBy(dx: b.u * 0.05, dy: b.u * 0.045), .centre, .middle, [b.kicker(c, 0.026), b.title(c, 0.12, 3)] + (text.height > b.u * 0.4 ? [b.sub(c, 0.032, 3), b.pill(c, 0.03)] : []))
    }
    static func arches(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.pop, s = b.safe, gap = b.u * 0.03, w = (s.width - gap * 2) / 3, y = b.H * (b.story ? 0.4 : 0.38), h = b.H * (b.story ? 0.36 : 0.4)
        b.back = .color(g)
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: y - s.minY - b.u * 0.07), .centre, .middle, [b.kicker(g), b.title(g, 0.12, 2), b.sub(g, 0.034, 2)])
        for i in 0..<3 { let lift = i == 1 ? b.u * 0.04 : 0; b.photo(CGRect(x: s.minX + Double(i) * (w + gap), y: y - lift, width: w, height: h + lift), i, on: g, frame: .arch) }
        b.stack(CGRect(x: s.minX, y: y + h + b.u * 0.05, width: s.width, height: s.maxY - y - h - b.u * 0.05), .centre, .middle, [b.pill(g), b.site(g)])
    }
    static func framed(_ b: inout Board) {
        let g = b.pal.soft, s = b.safe, kinds: [ShapeSpec.Kind] = [.flower, .hexagon, .burst, .diamond, .ticket], kind = kinds[b.turn % 5], d = b.wide ? b.H * 0.82 : min(b.W * 0.78, b.H * 0.5), x = b.wide ? b.W - d * 0.58 : b.W / 2, y = b.wide ? b.H / 2 : b.H * (b.story ? 0.35 : b.ratio > 0.9 ? 0.32 : 0.33)
        b.back = .color(g); b.shape(kind, b.square(x, y, d * 1.12), b.patch(g)); b.photo(b.square(x, y, d), on: g, frame: kind)
        for (dx, dy, q) in [(-0.52, -0.34, 0.12), (0.5, 0.36, 0.09), (0.46, -0.44, 0.06)] { b.shape(.sparkle, b.square(x + d * dx, y + d * dy, d * q), b.accent(g)) }
        if b.wide { b.stack(CGRect(x: s.minX, y: s.minY, width: x - d * 0.64 - s.minX, height: s.height), .left, .middle, [b.kicker(g), b.title(g, 0.14), b.sub(g), b.pill(g)]) } else { b.stack(CGRect(x: s.minX, y: y + d * 0.6, width: s.width, height: s.maxY - y - d * 0.6), .centre, .middle, [b.kicker(g), b.title(g, 0.11, 2), b.sub(g, 0.034, 3), b.pill(g)]) }
    }
    static func dome(_ b: inout Board) {
        // A hill of paper in front of the photo.
        let p = b.pal.paper, s = b.safe, d = b.W * 1.9, low = b.H * (b.story ? 0.52 : 0.49)
        b.photo(CGRect(x: 0, y: 0, width: b.W, height: low + b.W * 0.17)); b.shape(.circle, b.square(b.W / 2, low + d / 2 - b.u * 0.03, d), b.patch(p)); b.shape(.circle, b.square(b.W / 2, low + d / 2, d), p)
        b.stack(CGRect(x: s.minX, y: low + b.u * 0.1, width: s.width, height: s.maxY - low - b.u * 0.1), .centre, .middle, [b.kicker(p), b.title(p, 0.115, 2), b.sub(p, 0.034, 3), b.pill(p)])
    }
    static func corner(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.pop, s = b.safe, d = b.wide ? b.H * 1.24 : b.W * (b.story ? 1.06 : 0.86), x = b.wide ? b.W - d * 0.34 : b.W * 0.66, y = b.wide ? b.H * 0.42 : d * 0.38
        b.back = .color(g); b.outline(b.square(x, y, d * 1.09), b.accent(g).faded(0.55), b.u * 0.005, kind: .circle); b.photo(b.square(x, y, d), on: g, frame: .circle)
        if b.wide { b.stack(CGRect(x: s.minX, y: s.minY, width: x - d * 0.56 - s.minX, height: s.height), .left, .bottom, [b.kicker(g), b.title(g, 0.13), b.sub(g, 0.034, 3), b.pill(g)]) } else { b.stack(CGRect(x: s.minX, y: y + d * 0.58, width: s.width, height: s.maxY - y - d * 0.58), .left, .bottom, [b.kicker(g), b.title(g, 0.12, 2), b.sub(g, 0.034, 3), b.pill(g)]) }
    }
    static func ticketPhoto(_ b: inout Board) {
        let g = b.pal.pop, p = b.pal.paper.far(g) > 0.3 ? b.pal.paper : b.pal.soft, s = b.safe
        b.back = .color(g); b.shape(.stripes, b.all, b.read(g), points: 14, opacity: 0.05)
        if b.wide {
            let box = b.all.insetBy(dx: b.m, dy: b.m * 1.3); b.shape(.ticket, box, p); b.lift(); b.photo(CGRect(x: box.minX + b.u * 0.11, y: box.minY + b.u * 0.06, width: box.width * 0.3, height: box.height - b.u * 0.12), on: p, corner: b.u * 0.02)
            b.stack(CGRect(x: box.minX + box.width * 0.42, y: box.minY + b.u * 0.07, width: box.width * 0.34, height: box.height - b.u * 0.14), .left, .middle, [b.kicker(p), b.title(p, 0.12), b.sub(p, 0.032, 3)])
            for i in 0..<13 { b.shape(.circle, b.square(box.minX + box.width * 0.79, box.minY + b.u * 0.06 + (box.height - b.u * 0.12) * Double(i) / 12, b.u * 0.009), b.read(p), opacity: 0.4) }
            b.stack(CGRect(x: box.minX + box.width * 0.81, y: box.minY + b.u * 0.08, width: box.width * 0.13, height: box.height - b.u * 0.16), .centre, .middle, [b.big(p, 0.12).with { $0.lines = 2 }, b.site(p, 0.02)])
        } else {
            let box = s.insetBy(dx: 0, dy: b.story ? b.H * 0.03 : 0); b.shape(.ticket, box, p); b.lift(); b.photo(CGRect(x: box.minX + b.u * 0.06, y: box.minY + b.u * 0.06, width: box.width - b.u * 0.12, height: box.height * 0.5 - b.u * 0.15), on: p, corner: b.u * 0.025)
            for i in 0..<17 { b.shape(.circle, b.square(box.minX + b.u * 0.13 + (box.width - b.u * 0.26) * Double(i) / 16, box.midY, b.u * 0.009), b.read(p), opacity: 0.4) }
            b.stack(CGRect(x: box.minX + b.u * 0.07, y: box.midY + b.u * 0.06, width: box.width - b.u * 0.14, height: box.height / 2 - b.u * 0.12), .centre, .middle, [b.kicker(p), b.title(p, 0.11, 2), b.sub(p, 0.032, 3), b.big(p, 0.09).with { $0.gap = b.u * 0.045 }])
        }
    }
    static func review(_ b: inout Board) {
        let g = b.flip ? b.pal.soft : b.pal.pop, p = b.pal.paper.far(g) > (b.flip ? 0.08 : 0.25) ? b.pal.paper : b.flip ? b.pale : b.pal.soft, s = b.safe, d = b.u * 0.26, box = b.wide ? b.all.insetBy(dx: b.W * 0.17, dy: b.H * 0.17) : CGRect(x: s.minX, y: b.H * (b.story ? 0.27 : 0.2), width: s.width, height: b.H * (b.story ? 0.48 : 0.62))
        b.back = .color(g); b.rect(box, p, corner: b.u * 0.05, shadow: true); b.photo(b.square(box.midX, box.minY, d), on: p, frame: .circle, border: p, borderWidth: 0.05)
        let y = box.minY + d * 0.68; for i in 0..<5 { b.shape(.star, b.square(box.midX + (Double(i) - 2) * b.u * 0.062, y + b.u * 0.02, b.u * 0.05), b.accent(p)) }
        b.stack(CGRect(x: box.minX + b.u * 0.07, y: y + b.u * 0.075, width: box.width - b.u * 0.14, height: box.maxY - y - b.u * 0.14), .centre, .middle, [b.title(p, 0.075, 6).with { $0.caps = false }, b.sub(p, 0.032, 2).with { $0.font = b.look.strong; $0.gap = b.u * 0.05 }])
        b.stack(CGRect(x: s.minX, y: box.maxY + b.u * 0.03, width: s.width, height: max(s.maxY - box.maxY - b.u * 0.03, b.u * 0.03)), .centre, .middle, [b.site(g)]); if !b.wide { b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: box.minY - d / 2 - s.minY - b.u * 0.02), .centre, .middle, [b.kicker(g)]) }
    }
}
