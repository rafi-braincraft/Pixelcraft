import CoreGraphics
import Foundation

/// Designs made of words and shapes.
nonisolated extension Layouts {
    static func bigType(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.pop, s = b.safe, line = b.read(g).faded(0.5), low = s.maxY - b.u * 0.1
        b.back = .color(g); b.put(b.kicker(g), CGRect(x: s.minX, y: s.minY, width: s.width * 0.62, height: b.u * 0.05), .left); b.put(b.site(g), CGRect(x: s.minX + s.width * 0.62, y: s.minY, width: s.width * 0.38, height: b.u * 0.05), .right); b.rule(s.minX, s.minY + b.u * 0.075, s.width, line); b.rule(s.minX, low - b.u * 0.04, s.width, line)
        b.stack(CGRect(x: s.minX, y: s.minY + b.u * 0.12, width: s.width, height: low - s.minY - b.u * 0.21), .left, .middle, [b.title(g, 0.32, 5)]); b.put(b.sub(g, 0.032, 2), CGRect(x: s.minX, y: low, width: s.width * 0.64, height: b.u * 0.1), .left); b.put(b.pill(g, 0.028), CGRect(x: s.minX + s.width * 0.66, y: low, width: s.width * 0.34, height: b.u * 0.1), .right)
    }
    static func quote(_ b: inout Board) {
        let g = [b.pal.paper, b.pal.soft, b.pal.pop][b.turn % 3], s = b.safe
        b.back = .color(g); let mark = Board.Item(text: "“", font: "Georgia-Bold", size: b.u * 0.5, color: b.accent(g), name: "Quote mark")
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: s.height - b.u * 0.1), b.flip ? .left : .centre, .middle, [mark, b.title(g, 0.15, 6).gapped(-b.u * 0.12), b.sub(g, 0.034, 2).with { $0.font = b.look.strong; $0.gap = b.u * 0.06 }]); b.stack(s, b.flip ? .left : .centre, .bottom, [b.site(g)])
    }
    static func quoteBox(_ b: inout Board) {
        let g = b.flip ? b.pal.soft : b.pal.paper, c = b.accent(g), s = b.safe, box = b.story ? CGRect(x: s.minX, y: b.H * 0.22, width: s.width, height: b.H * 0.56) : s, t = b.u * 0.012, k = b.u * 0.13
        b.back = .color(g); for (x, y, dx, dy) in [(box.minX, box.minY, 1.0, 1.0), (box.maxX, box.minY, -1, 1), (box.minX, box.maxY, 1, -1), (box.maxX, box.maxY, -1, -1)] { b.rect(CGRect(x: min(x, x + dx * k), y: min(y, y + dy * t), width: k, height: t), c); b.rect(CGRect(x: min(x, x + dx * t), y: min(y, y + dy * k), width: t, height: k), c) }
        b.stack(box.insetBy(dx: b.u * 0.09, dy: b.u * 0.13), .centre, .middle, [b.kicker(g), b.title(g, 0.15, 6), b.sub(g, 0.034, 2).with { $0.gap = b.u * 0.06 }])
    }
    static func invitation(_ b: inout Board) {
        let g = b.pal.paper, c = b.accent(g), f = b.all.insetBy(dx: b.u * 0.05, dy: b.story ? b.H * 0.07 : b.u * 0.05)
        b.outline(f, c, b.u * 0.006); b.outline(f.insetBy(dx: b.u * 0.022, dy: b.u * 0.022), c, b.u * 0.002); for (x, y) in [(f.minX, f.minY), (f.maxX, f.minY), (f.minX, f.maxY), (f.maxX, f.maxY)] { b.shape(.diamond, b.square(x, y, b.u * 0.075), g); b.shape(.diamond, b.square(x, y, b.u * 0.04), c) }
        let r = b.stack(f.insetBy(dx: b.u * 0.12, dy: b.u * 0.13), .centre, .middle, [b.kicker(g, 0.026), b.script(b.w.title, g, 0.17).with { $0.flex = true; $0.gap = b.u * 0.06 }, b.sub(g, 0.036, 4).with { $0.gap = b.u * 0.055 }, b.big(g, 0.07).with { $0.caps = true; $0.track = 0.06; $0.lines = 2; $0.gap = b.u * 0.065; $0.color = b.read(g) }, b.small(b.w.cta, g, 0.028).with { $0.lines = 2; $0.gap = b.u * 0.05 }])
        b.shape(.sparkle, b.square(b.W / 2, max(r.minY - b.u * 0.07, f.minY + b.u * 0.07), b.u * 0.05), c)
    }
    static func garland(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.soft, leaf = b.pal.pop.luminance > 0.02 ? b.pal.pop : b.accent(g), other = b.pal.soft.far(g) > 0.1 ? b.pal.soft : b.pal.ink.mixed(g, 0.55), q = b.u * 0.2
        b.back = .color(g)
        for (x, y, a) in [(0.0, 0.0, 0.0), (b.W, 0, 90), (b.W, b.H, 180), (0, b.H, 270)] { let n = b.layers.count; for (i, d) in [-6.0, 24, 52, 80, 108].enumerated() { let t = d * .pi / 180, r = q * [1.15, 1.3, 1.02, 1.32, 1.1][i], k = q * [0.95, 0.7, 1.05, 0.72, 0.9][i]; b.shape(.leaf, b.square(x + cos(t) * r, y + sin(t) * r, k), i % 2 == 0 ? leaf : other, turn: d + 45) }; b.shape(.flower, b.square(x + q * 0.52, y + q * 0.52, q * 0.72), i(b, a) ? leaf : other, points: 6); b.shape(.circle, b.square(x + q * 0.52, y + q * 0.52, q * 0.2), g); b.tilt(from: n, a, around: CGPoint(x: x, y: y)) }
        func i(_ b: Board, _ a: Double) -> Bool { a == 90 || a == 270 }
        b.stack(b.all.insetBy(dx: b.u * 0.15, dy: b.story ? b.H * 0.2 : b.u * 0.24), .centre, .middle, [b.kicker(g, 0.026), b.script(b.w.title, g, 0.16).with { $0.flex = true; $0.gap = b.u * 0.055 }, b.sub(g, 0.036, 4).with { $0.gap = b.u * 0.05 }, b.small(b.w.big, g, 0.044).with { $0.lines = 2; $0.gap = b.u * 0.055 }, b.small(b.w.cta, g, 0.028).with { $0.lines = 2 }])
    }
    static func note(_ b: inout Board) {
        let g = b.flip ? b.pal.pop : b.pal.soft, c = RGBA(hex: "FFFDF6")!, s = b.safe, n = b.layers.count, box = b.wide ? b.all.insetBy(dx: b.W * 0.2, dy: b.H * 0.12) : CGRect(x: s.minX, y: b.H * (b.story ? 0.2 : 0.12), width: s.width, height: b.H * (b.story ? 0.58 : 0.76)), ink = RGBA(hex: "2A2A33")!
        b.back = .color(g); b.rect(box, c, corner: b.u * 0.012, shadow: true); b.shape(.dots, box.insetBy(dx: b.u * 0.03, dy: b.u * 0.03), RGBA(hex: "8A8FA0")!, points: 22, amount: 0.02, opacity: 0.45); b.tape(box.midX, box.minY, b.patch(c), -3)
        let pop = b.pal.pop.contrast(c) >= 3 ? b.pal.pop : ink; b.stack(box.insetBy(dx: b.u * 0.08, dy: b.u * 0.1), .centre, .middle, [b.kicker(c, 0.026).tinted(pop), b.title(c, 0.11, 5).tinted(ink), b.sub(c, 0.036, 4).tinted(ink), b.script(b.w.cta, c, 0.07).tinted(pop)]); b.tilt(from: n, b.flip ? -2.5 : 2, around: CGPoint(x: b.W / 2, y: b.H / 2))
    }
    static func numbered(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.soft, c = b.pal.pop, s = b.safe, rows = Array(b.w.items.prefix(5)), top = b.wide ? b.H : b.H * (b.story ? 0.34 : 0.33)
        b.back = .color(g)
        if b.wide { b.rect(b.r(0, 0, 0.4, 1), c); b.stack(b.r(0, 0, 0.4, 1).insetBy(dx: b.m * 0.8, dy: b.m), .left, .middle, [b.kicker(c), b.title(c, 0.13, 4), b.sub(c, 0.034, 4)]); b.list(b.r(0.46, 0.09, 0.95, 0.91), rows, on: g, mark: .number, size: 0.05); return }
        b.rect(CGRect(x: 0, y: 0, width: b.W, height: top), c); b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: top - s.minY - b.u * 0.05), .left, .middle, [b.kicker(c), b.title(c, 0.115, 2)]); b.list(CGRect(x: s.minX, y: top + b.u * 0.05, width: s.width, height: s.maxY - top - b.u * 0.13), rows, on: g, mark: .number, size: 0.042); b.stack(s, .left, .bottom, [b.site(g)])
    }
    static func menu(_ b: inout Board) {
        let g = b.pal.paper, s = b.safe.insetBy(dx: b.u * 0.03, dy: b.u * 0.03), c = b.accent(g), half = b.wide
        b.outline(b.all.insetBy(dx: b.u * 0.035, dy: b.story ? b.H * 0.05 : b.u * 0.035), c, b.u * 0.004)
        if half { b.stack(CGRect(x: s.minX, y: s.minY, width: s.width * 0.36, height: s.height), .left, .middle, [b.kicker(g), b.title(g, 0.14, 3), b.sub(g, 0.032, 3)]); b.prices(CGRect(x: s.minX + s.width * 0.44, y: s.minY, width: s.width * 0.56, height: s.height), b.w.items, on: g, size: 0.045); return }
        let t = b.stack(CGRect(x: s.minX, y: s.minY + b.u * 0.02, width: s.width, height: b.H * 0.2), .centre, .top, [b.kicker(g), b.title(g, 0.12, 2)]), y = t.maxY + b.u * 0.055; b.rule(s.midX - b.u * 0.17, y, b.u * 0.13, c); b.rule(s.midX + b.u * 0.04, y, b.u * 0.13, c); b.shape(.diamond, b.square(s.midX, y + b.u * 0.001, b.u * 0.026), c)
        b.prices(CGRect(x: s.minX, y: y + b.u * 0.05, width: s.width, height: s.maxY - y - b.u * 0.17), b.w.items, on: g, size: 0.042); b.stack(s, .centre, .bottom, [b.sub(g, 0.03, 2)])
    }
    static func menuPhoto(_ b: inout Board) {
        let g = b.deep, s = b.safe, cut = b.H * (b.story ? 0.33 : 0.32)
        b.back = .color(g); if b.wide { b.photo(b.r(0, 0, 0.42, 1), on: g); let t = b.stack(CGRect(x: b.W * 0.47, y: s.minY, width: s.maxX - b.W * 0.47, height: b.H * 0.28), .left, .top, [b.kicker(g), b.title(g, 0.12, 2)]); b.prices(CGRect(x: b.W * 0.47, y: t.maxY + b.u * 0.05, width: s.maxX - b.W * 0.47, height: s.maxY - t.maxY - b.u * 0.05), b.w.items, on: g, size: 0.042); return }
        b.photo(CGRect(x: 0, y: 0, width: b.W, height: cut), on: g); b.fade(CGRect(x: 0, y: cut * 0.3, width: b.W, height: cut * 0.7), g, 1); b.rect(CGRect(x: 0, y: cut - b.u * 0.006, width: b.W, height: b.u * 0.012), g); let t = b.stack(CGRect(x: s.minX, y: cut * 0.72, width: s.width, height: b.H * 0.18), .left, .top, [b.kicker(g).tinted(b.pale), b.title(g, 0.13, 2).tinted(b.pale)]); b.prices(CGRect(x: s.minX, y: t.maxY + b.u * 0.05, width: s.width, height: s.maxY - t.maxY - b.u * 0.12), b.w.items, on: g, size: 0.042); b.stack(s, .left, .bottom, [b.site(g)])
    }
    static func rings(_ b: inout Board) {
        let g = b.pal.pop, p = b.pal.paper.far(g) > 0.25 ? b.pal.paper : b.pal.soft, d = b.u * 0.84, y = b.H / 2, x = b.W / 2
        b.back = .color(g); for i in (1...4).reversed() { b.outline(b.square(x, y, d + Double(i) * b.u * 0.2), p.faded(0.5 / Double(i)), b.u * 0.004, kind: .circle) }; b.shape(.circle, b.square(x, y, d), p); b.outline(b.square(x, y, d * 0.94), b.accent(p), b.u * 0.004, kind: .circle)
        b.stack(b.square(x, y, d * 0.69), .centre, .middle, [b.kicker(p, 0.026), b.title(p, 0.13, 3), b.sub(p, 0.03, 3), b.big(p, 0.08).with { $0.gap = b.u * 0.045 }]); if b.H > b.u * 1.15 { b.stack(b.safe, .centre, .bottom, [b.site(g)]) }
    }
    static func echo(_ b: inout Board) {
        let g = b.flip ? b.pal.pop : b.pal.paper, s = b.safe, t = b.fit(b.title(g, 0.42, 1), width: s.width), pitch = t.ink + b.u * 0.035, low = s.maxY - b.u * 0.2, count = max(min(Int((low - s.minY) / pitch), 9), 2), on = b.read(g), start = s.minY + (low - s.minY - pitch * Double(count)) / 2, hit = count / 2
        b.back = .color(g); for i in 0..<count { let box = CGRect(x: s.minX, y: start + pitch * Double(i), width: s.width, height: pitch); b.put(b.title(g, 0.42, 1).tinted(i == hit ? b.accent(g) : on.mixed(g, 0.72)), box) }
        b.stack(CGRect(x: s.minX, y: low + b.u * 0.02, width: s.width, height: b.u * 0.18), .centre, .bottom, [b.sub(g, 0.036, 2), b.pill(g)])
    }
    static func chat(_ b: inout Board) {
        let g = b.pal.soft, s = b.safe, rows = Array(b.w.items.prefix(b.story ? 6 : 4)), t = b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.22), .centre, .top, [b.kicker(g), b.title(g, 0.1, 2)]), y0 = t.maxY + b.u * 0.07, pitch = min((s.maxY - y0 - b.u * 0.06) / Double(max(rows.count, 1)), b.u * 0.22)
        b.back = .color(g)
        for (n, text) in rows.enumerated() { let mine = n % 2 == 1, c = mine ? b.pal.pop : b.pal.paper.far(g) > 0.1 ? b.pal.paper : RGBA.white, i = b.small(text, c, b.story ? 0.046 : 0.04).with { $0.lines = 2; $0.loose = 0.04 }, f = b.fit(i, width: s.width * 0.62), w = max(f.size.width + b.u * 0.05, b.u * 0.15), h = min(f.size.height + b.u * 0.055, pitch * 0.9), box = CGRect(x: mine ? s.maxX - w : s.minX, y: y0 + pitch * Double(n) + (pitch - h) / 2, width: w, height: h); b.shape(.bubble, CGRect(x: box.minX, y: box.minY, width: w, height: h * 1.2), c); if mine { b.layers[b.layers.count - 1].flipX = true }; b.put(i, box.insetBy(dx: b.u * 0.02, dy: b.u * 0.015)) }
        b.stack(s, .centre, .bottom, [b.site(g)])
    }
    static func date(_ b: inout Board) {
        let g = [b.pal.pop, b.pal.paper, b.pal.soft][b.turn % 3], s = b.safe, parts = b.w.big.split(separator: " ").map(String.init), day = parts.first ?? "24", month = parts.dropFirst().joined(separator: " ")
        b.back = .color(g); if b.wide { let r = b.put(Board.Item(text: day, font: b.look.head, size: b.H * 0.95, color: b.accent(g), name: "Day"), CGRect(x: s.minX, y: s.minY, width: b.W * 0.36, height: s.height), .left); b.rule(r.maxX + b.m * 0.8, s.minY, b.u * 0.004, b.read(g).faded(0.4), s.height); b.stack(CGRect(x: r.maxX + b.m * 1.6, y: s.minY, width: s.maxX - r.maxX - b.m * 1.6, height: s.height), .left, .middle, [b.kicker(g).saying(month), b.title(g, 0.13), b.sub(g), b.pill(g)]); return }
        let top = b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.43), .left, .top, [b.kicker(g, 0.05).saying(month), Board.Item(text: day, font: b.look.head, size: b.u * 0.62, color: b.accent(g), name: "Day", gap: b.u * 0.045, flex: true)]), y = top.maxY + b.u * 0.07; b.rule(s.minX, y, s.width, b.read(g).faded(0.4), b.u * 0.004); b.stack(CGRect(x: s.minX, y: y + b.u * 0.06, width: s.width, height: s.maxY - y - b.u * 0.06), .left, .middle, [b.kicker(g), b.title(g, 0.12, 3), b.sub(g), b.pill(g)])
    }
    static func percent(_ b: inout Board) {
        let g = b.flip ? b.pal.pop : b.pal.paper, s = b.safe, on = b.read(g)
        b.back = .color(g); b.shape(.circle, b.square(b.flip ? b.W : 0, b.H, b.u * 1.1), b.patch(g), opacity: 0.14)
        b.stack(s, b.wide ? .left : .centre, .middle, [b.kicker(g, 0.036).tinted(on), b.big(g, 0.7).with { $0.lines = 1; $0.gap = b.u * 0.05 }, b.title(g, 0.1, 2).with { $0.gap = b.u * 0.06 }, b.sub(g, 0.036, 2), b.pill(g)])
    }
    static func swiss(_ b: inout Board) {
        let g = b.pal.paper, across = b.wide ? 4 : 4, down = b.wide ? 4 : (b.story ? 4 : 3), k = b.wide ? b.H / 4 : b.W / 4, x0 = b.wide ? b.W - k * 4 : 0, tone = [b.pal.pop, b.pal.soft, b.pal.ink, b.pal.pop.mixed(b.pal.soft, 0.45)], s = b.safe; var dice = SeededRandom(seed: UInt64(b.turn + 11))
        for y in 0..<down { for x in 0..<across {
            let box = CGRect(x: x0 + Double(x) * k, y: Double(y) * k, width: k, height: k), c = tone[Int(dice.next() * 3.99)], e = tone[Int(dice.next() * 3.99)]; b.rect(box, c)
            let e2 = e.far(c) < 0.2 ? g : e, kind = Int(dice.next() * 6), a = Double(Int(dice.next() * 4)) * 90
            switch kind { case 0: b.shape(.circle, box.insetBy(dx: k * 0.12, dy: k * 0.12), e2); case 1: b.shape(.leaf, box, e2, turn: a); case 2: b.shape(.half, CGRect(x: box.minX, y: box.minY + k / 4, width: k, height: k / 2), e2, turn: a); case 3: b.shape(.ring, box.insetBy(dx: k * 0.1, dy: k * 0.1), e2, amount: 0.5); case 4: b.shape(.triangle, box, e2, turn: a); default: b.shape(.stripes, box, e2, points: 4) }
        } }
        if b.wide { b.stack(CGRect(x: s.minX, y: s.minY, width: x0 - s.minX - b.m * 0.6, height: s.height), .left, .middle, [b.kicker(g), b.title(g, 0.13, 4), b.sub(g, 0.034, 4), b.pill(g)]) } else { let y = k * Double(down) + b.u * 0.07; b.stack(CGRect(x: s.minX, y: y, width: s.width, height: s.maxY - y), .left, .middle, [b.kicker(g), b.title(g, 0.105, 2), b.sub(g, 0.034, 2), b.pill(g)]) }
    }
    static func party(_ b: inout Board) {
        let g = b.flip ? b.pal.soft : b.pal.pop, tone = [b.pal.pop, b.pal.ink, b.pal.paper, b.pal.soft].filter { $0.far(g) > 0.25 }
        // Above and below the words, not behind them.
        let band = b.H * (b.wide ? 0.17 : 0.21); b.back = .color(g); for (n, c) in tone.enumerated() { for low in [false, true] { b.shape(.confetti, CGRect(x: 0, y: low ? b.H - band : 0, width: b.W, height: band), c, points: 6, amount: 1, seed: 3 + n * 7 + b.turn % 5 + (low ? 31 : 0)) } }
        let s = CGRect(x: b.safe.minX, y: band + b.u * 0.035, width: b.safe.width, height: b.H - band * 2 - b.u * 0.07); b.stack(s, .centre, .middle, [b.kicker(g, 0.036), b.title(g, 0.19, 3), b.sub(g, 0.04, 3).with { $0.font = b.look.strong }, b.big(g, 0.09).with { $0.gap = b.u * 0.055 }, b.pill(g)])
    }
    static func waves(_ b: inout Board) {
        let g = b.pal.paper, s = b.safe, y = b.H * 0.6
        b.shape(.circle, b.square(b.W * (b.flip ? 0.84 : 0.16), b.H * 0.14, b.u * 0.34), b.pal.soft); b.shape(.wave, CGRect(x: 0, y: y, width: b.W, height: b.H - y), b.pal.soft, points: 6, amount: 0.3); b.shape(.wave, CGRect(x: -b.W * 0.1, y: y + b.H * 0.12, width: b.W * 1.2, height: b.H * 0.88 - y), b.pal.pop.mixed(b.pal.soft, 0.45), points: 8, amount: 0.2); b.shape(.wave, CGRect(x: 0, y: y + b.H * 0.23, width: b.W, height: b.H * 0.77 - y), b.pal.pop, points: 6, amount: 0.25); b.layers[b.layers.count - 1].flipX = true
        b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: y - s.minY - b.u * 0.03), .centre, .middle, [b.kicker(g), b.title(g, 0.135, 3), b.sub(g, 0.036, 3)]); b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: s.height), .centre, .bottom, [b.small(b.w.cta, b.pal.pop, 0.036), b.site(b.pal.pop)])
    }
    static func neon(_ b: inout Board) {
        let g = b.deep, c = [b.pal.pop, b.pal.ink, b.pal.soft].first { $0.contrast(g) > 4 } ?? .white, hue = c.luminance > 0.75 ? RGBA(hex: "FF4FD8")! : c, s = b.safe, x = b.W / 2, y = b.H / 2
        b.back = .gradient(GradientFill(colors: [g.mixed(hue, 0.12), g], angle: 90))
        let kind: ShapeSpec.Kind = [.circle, .arch, .hexagon, .rectangle][b.turn % 4], box = b.wide ? b.all.insetBy(dx: b.W * 0.12, dy: b.H * 0.1) : CGRect(x: b.W * 0.1, y: y - min(b.H * 0.4, b.W * 0.5), width: b.W * 0.8, height: min(b.H * 0.8, b.W * 1.0)); let f = b.wide ? ShapeSpec.Kind.rectangle : kind
        b.outline(box, hue, b.u * 0.02, kind: f, corner: f == .rectangle ? b.u * 0.05 : 0); b.layers[b.layers.count - 1].blur = BlurStyle(kind: .gaussian, radius: 0.03); b.outline(box, hue.mixed(.white, 0.7), b.u * 0.009, kind: f, corner: f == .rectangle ? b.u * 0.05 : 0)
        b.stack(CGRect(x: x - box.width * 0.34, y: y - box.height * 0.3, width: box.width * 0.68, height: box.height * 0.6), .centre, .middle, [b.kicker(g, 0.03).tinted(hue.mixed(.white, 0.35)), b.title(g, 0.15, 3).with { $0.color = .white; $0.glow = hue }, b.sub(g, 0.034, 3).tinted(hue.mixed(.white, 0.75))]); if b.H > b.u * 1.15 { b.stack(s, .centre, .bottom, [b.site(g).tinted(.white)]) }
    }
    static func sunset(_ b: inout Board) {
        let g = b.pal.paper, s = b.safe, d = b.wide ? b.H * 0.72 : min(b.W * 0.78, b.H * 0.64), x = b.wide ? b.W - d * 0.66 : b.W / 2, y = b.wide ? b.H * 0.66 : b.H * (b.story ? 0.44 : 0.47)
        for i in 0..<4 { let k = d * (1 - Double(i) * 0.2); b.shape(.half, CGRect(x: x - k / 2, y: y - k / 2, width: k, height: k / 2), [b.pal.pop, b.pal.soft, b.pal.pop.mixed(b.pal.soft, 0.5), b.pal.ink][i]) }; for i in 0..<4 { let t = b.u * (0.026 - Double(i) * 0.005); b.rect(CGRect(x: x - d / 2, y: y + b.u * (0.02 + Double(i) * 0.045), width: d, height: t), [b.pal.pop, b.pal.pop.mixed(b.pal.soft, 0.5), b.pal.soft, b.pal.ink][i]) }
        if b.wide { b.stack(CGRect(x: s.minX, y: s.minY, width: x - d / 2 - s.minX - b.m, height: s.height), .left, .middle, [b.kicker(g), b.title(g, 0.14), b.sub(g), b.pill(g)]) } else { b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: y - d / 2 - s.minY - b.u * 0.01), .centre, .middle, [b.kicker(g)]); b.stack(CGRect(x: s.minX, y: y + b.u * 0.25, width: s.width, height: s.maxY - y - b.u * 0.25), .centre, .middle, [b.title(g, 0.14, 2), b.sub(g, 0.036, 3), b.pill(g)]) }
    }
    static func coupon(_ b: inout Board) {
        let g = b.flip ? b.pal.soft : b.pal.ink, c = b.pal.pop.far(g) > 0.3 ? b.pal.pop : b.pal.paper, s = b.safe, w = b.wide ? b.W * 0.82 : s.width, h = b.wide ? b.H * 0.66 : b.H * (b.story ? 0.42 : 0.56), box = CGRect(x: b.W / 2 - w / 2, y: b.H * (b.story ? 0.33 : b.wide ? 0.17 : 0.24), width: w, height: h), on = b.read(c)
        b.back = .color(g); b.shape(.ticket, box, c); b.lift(); b.outline(box.insetBy(dx: b.u * 0.075, dy: b.u * 0.045), on.faded(0.35), b.u * 0.003, corner: b.u * 0.02)
        let i = box.insetBy(dx: b.u * 0.12, dy: b.u * 0.09), cut = box.minY + h * 0.76; for n in 0..<21 { b.rect(CGRect(x: i.minX + i.width * Double(n) / 20 - b.u * 0.008, y: cut, width: b.u * 0.016, height: b.u * 0.004), on.faded(0.6)) }
        b.stack(CGRect(x: i.minX, y: i.minY, width: i.width, height: cut - i.minY - b.u * 0.035), .centre, .middle, [b.kicker(c).tinted(on), b.big(c, 0.32).with { $0.color = on; $0.lines = 2 }, b.title(c, 0.07, 2)]); b.put(b.small(b.w.cta, c, 0.036).with { $0.track = 0.08; $0.caps = true }, CGRect(x: i.minX, y: cut + b.u * 0.012, width: i.width, height: box.maxY - cut - b.u * 0.075))
        if !b.wide { b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: box.minY - s.minY - b.u * 0.07), .centre, .middle, [b.script("just for you", g, 0.09)]) }; b.stack(CGRect(x: s.minX, y: box.maxY + b.u * 0.03, width: s.width, height: s.maxY - box.maxY - b.u * 0.03), .centre, .middle, [b.sub(g, 0.032, 2)])
    }
    static func thisOrThat(_ b: inout Board) {
        let g = b.pal.paper, l = b.pal.soft, r = b.pal.pop, s = b.safe, rows = b.w.items.prefix(6).map { $0.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) } }.filter { $0.count == 2 }, t = b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.2), .centre, .top, [b.kicker(g), b.title(g, 0.12, 2)]), room = s.maxY - t.maxY - b.u * 0.14, pitch = min(room / Double(max(rows.count, 1)), b.u * (b.story ? 0.2 : 0.17)), y0 = t.maxY + b.u * 0.07 + (room - pitch * Double(rows.count)) * 0.4, gap = b.u * 0.022, w = (s.width - gap) / 2
        let size = rows.flatMap { $0 }.map { b.fit(b.small($0, l, 0.045), width: w * 0.8).spec.fontSize }.min() ?? 30
        for (n, p) in rows.enumerated() { for (k, c) in [l, r].enumerated() { let box = CGRect(x: s.minX + Double(k) * (w + gap), y: y0 + pitch * Double(n), width: w, height: pitch - gap); b.rect(box, c, corner: box.height / 2); b.put(b.small(p[k], c).with { $0.size = size }, box.insetBy(dx: w * 0.08, dy: 0)) } }; b.stack(s, .centre, .bottom, [b.site(g)])
    }
    static func checks(_ b: inout Board) {
        let g = b.pal.pop, p = b.pal.paper.far(g) > 0.25 ? b.pal.paper : b.pal.soft, s = b.safe, n = b.layers.count, box = b.wide ? b.all.insetBy(dx: b.W * 0.16, dy: b.H * 0.09) : CGRect(x: s.minX, y: b.H * (b.story ? 0.17 : 0.08), width: s.width, height: b.H * (b.story ? 0.66 : 0.84))
        b.back = .color(g); b.rect(box, p.mixed(g, 0.45), corner: b.u * 0.03, turn: 3.5); b.rect(box, p, corner: b.u * 0.03, shadow: true); for i in 0..<9 { b.shape(.circle, b.square(box.minX + box.width * (0.1 + 0.1 * Double(i)), box.minY + b.u * 0.035, b.u * 0.024), g) }
        let i = box.insetBy(dx: b.u * 0.07, dy: b.u * 0.085), t = b.stack(CGRect(x: i.minX, y: i.minY + b.u * 0.01, width: i.width, height: i.height * 0.3), .left, .top, [b.kicker(p, 0.026), b.title(p, 0.095, 2)]); b.list(CGRect(x: i.minX, y: t.maxY + b.u * 0.045, width: i.width, height: i.maxY - t.maxY - b.u * 0.045), Array(b.w.items.prefix(6)), on: p, mark: b.flip ? .box : .tick, size: 0.038); _ = n
    }
    static func halves(_ b: inout Board) {
        let g = b.pal.paper, c = b.pal.pop, s = b.safe
        if b.wide { b.rect(b.r(0.5, 0, 1, 1), c); b.stack(b.r(0, 0, 0.5, 1).insetBy(dx: b.m, dy: b.m), .left, .middle, [b.kicker(g), b.title(g, 0.15, 4)]); b.stack(b.r(0.5, 0, 1, 1).insetBy(dx: b.m, dy: b.m), .left, .middle, [b.big(c, 0.24).with { $0.lines = 2 }, b.sub(c, 0.04, 5), b.pill(c)]); return }
        let cut = b.H * 0.52; b.rect(CGRect(x: 0, y: cut, width: b.W, height: b.H - cut), c); b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: cut - s.minY - b.u * 0.06), .left, .bottom, [b.kicker(g), b.title(g, 0.18, 3)]); b.stack(CGRect(x: s.minX, y: cut + b.u * 0.07, width: s.width, height: s.maxY - cut - b.u * 0.07), .left, .top, [b.big(c, 0.17).with { $0.lines = 2 }, b.sub(c, 0.042, 4), b.pill(c)])
    }
    static func tapes(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.ink, a = b.pal.pop.far(g) > 0.3 ? b.pal.pop : b.pal.soft, c = b.pal.soft.far(g) > 0.25 && b.pal.soft.far(a) > 0.15 ? b.pal.soft : b.read(g), word = (b.w.kicker.isEmpty ? b.w.title : b.w.kicker), long = hypot(b.W, b.H), h = b.u * 0.085; b.back = .color(g)
        let y1 = b.H * (b.story ? 0.24 : 0.17), y2 = b.H * (b.story ? 0.77 : 0.82)
        for (y, c, t) in [(y1, a, -7.0), (y2, c, 6)] { let n = b.layers.count; b.rect(CGRect(x: b.W / 2 - long / 2, y: y - h / 2, width: long, height: h), c); let i = Board.Item(text: Array(repeating: word, count: 14).joined(separator: "  ✦  "), font: b.look.strong, size: h * 0.44, color: b.read(c), caps: true, track: 0.06, name: "Tape"), one = b.fit(i.saying(word + "  ✦  "), width: 9999), count = max(Int(long / max(one.size.width - one.side * 2, 1)), 2); b.put(i.saying(Array(repeating: word, count: count).joined(separator: "  ✦  ")), CGRect(x: b.W / 2 - long / 2, y: y - h / 2, width: long, height: h)); b.tilt(from: n, t, around: CGPoint(x: b.W / 2, y: y)) }
        b.stack(CGRect(x: b.safe.minX, y: y1 + b.u * 0.15, width: b.safe.width, height: y2 - y1 - b.u * 0.3), .centre, .middle, [b.title(g, 0.18, 3), b.sub(g, 0.036, 3), b.pill(g)])
    }
    static func cards(_ b: inout Board) {
        let g = b.pal.soft, s = b.safe, box = b.wide ? b.all.insetBy(dx: b.W * 0.2, dy: b.H * 0.15) : CGRect(x: s.minX + b.u * 0.04, y: b.H * (b.story ? 0.25 : 0.17), width: s.width - b.u * 0.08, height: b.H * (b.story ? 0.48 : 0.64)), c = b.pal.paper.far(g) > 0.1 ? b.pal.paper : RGBA.white
        b.back = .color(g); b.rect(box, b.pal.pop, corner: b.u * 0.05, turn: -7); b.rect(box, b.pal.ink, corner: b.u * 0.05, turn: 5); b.rect(box, c, corner: b.u * 0.05, shadow: true); b.stack(box.insetBy(dx: b.u * 0.07, dy: b.u * 0.07), .centre, .middle, [b.kicker(c), b.title(c, 0.115, 4), b.sub(c, 0.034, 4), b.pill(c)]); b.stack(s, .centre, .bottom, [b.site(g)])
    }
    static func calendar(_ b: inout Board) {
        let g = b.flip ? b.pal.soft : b.pal.paper, c = b.pal.pop, s = b.safe, parts = b.w.big.split(separator: " ").map(String.init), w = b.wide ? b.H * 0.66 : min(b.W * 0.56, b.H * 0.42), x = b.wide ? b.W * 0.24 : b.W / 2, y = b.wide ? b.H / 2 : s.minY + w * 0.62 + (b.story ? b.H * 0.04 : 0), page = CGRect(x: x - w / 2, y: y - w * 0.56, width: w, height: w * 1.12), white = RGBA(hex: "FFFEFB")!
        b.back = .color(g); b.rect(page, white, corner: w * 0.09, shadow: true); b.rect(CGRect(x: page.minX, y: page.minY, width: w, height: w * 0.3), c, corner: w * 0.09); b.rect(CGRect(x: page.minX, y: page.minY + w * 0.16, width: w, height: w * 0.14), c); for k in [0.28, 0.72] { b.rect(CGRect(x: page.minX + w * k - w * 0.022, y: page.minY - w * 0.06, width: w * 0.044, height: w * 0.14), b.pal.ink, corner: w * 0.022) }
        b.put(Board.Item(text: parts.dropFirst().joined(separator: " "), font: b.look.strong, size: w * 0.13, color: b.read(c), caps: true, track: 0.12, name: "Month"), CGRect(x: page.minX + w * 0.1, y: page.minY + w * 0.08, width: w * 0.8, height: w * 0.18)); b.put(Board.Item(text: parts.first ?? "24", font: b.look.head, size: w * 0.62, color: RGBA(hex: "1C1C22")!, name: "Day"), CGRect(x: page.minX + w * 0.1, y: page.minY + w * 0.36, width: w * 0.8, height: w * 0.68))
        if b.wide { b.stack(CGRect(x: page.maxX + b.m, y: s.minY, width: s.maxX - page.maxX - b.m, height: s.height), .left, .middle, [b.kicker(g), b.title(g, 0.13), b.sub(g), b.pill(g)]) } else { b.stack(CGRect(x: s.minX, y: page.maxY + b.u * 0.07, width: s.width, height: s.maxY - page.maxY - b.u * 0.07), .centre, .middle, [b.kicker(g), b.title(g, 0.115, 2), b.sub(g, 0.036, 3), b.pill(g)]) }
    }
    static func window(_ b: inout Board) {
        let g = b.pal.pop, p = b.pal.paper.far(g) > 0.25 ? b.pal.paper : b.pal.soft, s = b.safe, box = b.wide ? b.all.insetBy(dx: b.W * 0.12, dy: b.H * 0.12) : CGRect(x: s.minX, y: b.H * (b.story ? 0.23 : 0.14), width: s.width, height: b.H * (b.story ? 0.52 : 0.68)), bar = b.u * 0.09, line = b.read(p)
        b.back = .color(g); b.shape(.checks, b.all, b.read(g), points: 12, opacity: 0.05); b.rect(box.offsetBy(dx: b.u * 0.022, dy: b.u * 0.022), line, corner: b.u * 0.03); b.rect(box, p, corner: b.u * 0.03); b.outline(box, line, b.u * 0.006, corner: b.u * 0.03); b.rule(box.minX, box.minY + bar, box.width, line, b.u * 0.006); for (i, h) in ["FF5F57", "FEBC2E", "28C840"].enumerated() { b.shape(.circle, b.square(box.minX + b.u * (0.06 + Double(i) * 0.05), box.minY + bar / 2, b.u * 0.03), RGBA(hex: h)!) }; b.put(b.site(p, 0.024), CGRect(x: box.minX + b.u * 0.25, y: box.minY, width: box.width - b.u * 0.3, height: bar), .right)
        b.stack(CGRect(x: box.minX, y: box.minY + bar, width: box.width, height: box.height - bar).insetBy(dx: b.u * 0.07, dy: b.u * 0.07), .centre, .middle, [b.kicker(p), b.title(p, 0.14, 3), b.sub(p, 0.036, 3), b.pill(p)])
    }
    static func poll(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.pal.soft, s = b.safe, rows = Array(b.w.items.prefix(4)), t = b.stack(CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.36), .left, .top, [b.kicker(g), b.title(g, 0.12, 3)]), room = s.maxY - t.maxY - b.u * 0.15, pitch = min(room / Double(max(rows.count, 1)), b.u * (b.story ? 0.22 : 0.18)), y0 = t.maxY + b.u * 0.08 + (room - pitch * Double(rows.count)) * 0.35, c = b.pal.pop, base = b.read(g).faded(0.09), share = [[62, 38], [46, 31, 23], [44, 27, 18, 11]]
        b.back = .color(g); for (n, r) in rows.enumerated() { let box = CGRect(x: s.minX, y: y0 + pitch * Double(n), width: s.width, height: pitch * 0.8), part = Double(share[max(min(rows.count, 4) - 2, 0)][min(n, share[max(min(rows.count, 4) - 2, 0)].count - 1)]) / 100, fill = n == 0 ? c : b.read(g).mixed(g, 0.68); b.rect(box, base, corner: box.height * 0.28); b.rect(CGRect(x: box.minX, y: box.minY, width: max(box.width * part, box.height), height: box.height), fill, corner: box.height * 0.28); let long = b.fit(b.small(r, g, 0.038), width: s.width * 0.7).size.width > box.width * part - b.u * 0.05; b.put(b.small(r, long ? g : fill, 0.038), CGRect(x: long ? box.minX + max(box.width * part, box.height) + b.u * 0.025 : box.minX + b.u * 0.045, y: box.minY, width: long ? box.maxX - b.u * 0.17 - box.minX - max(box.width * part, box.height) - b.u * 0.025 : box.width * part - b.u * 0.07, height: box.height), .left); b.put(b.small("\(Int(part * 100))%", g, 0.036), CGRect(x: box.maxX - b.u * 0.16, y: box.minY, width: b.u * 0.13, height: box.height), .right) }
        b.stack(s, .left, .bottom, [b.site(g)])
    }
    static func receipt(_ b: inout Board) {
        let g = b.pal.pop, c = RGBA(hex: "FFFDF7")!, ink = RGBA(hex: "24242A")!, s = b.safe, w = b.wide ? b.H * 0.86 : b.W * 0.76, box = CGRect(x: b.W / 2 - w / 2, y: b.H * (b.story ? 0.16 : 0.07), width: w, height: b.H * (b.story ? 0.68 : 0.86)), n = b.layers.count, look = "SpecialElite-Regular"; b.back = .color(g)
        b.rect(box, c, shadow: true); let teeth = 14; for i in 0..<teeth { b.shape(.triangle, CGRect(x: box.minX + w * Double(i) / Double(teeth), y: box.maxY - 1, width: w / Double(teeth), height: b.u * 0.035), c, turn: 180) }
        let i = box.insetBy(dx: w * 0.09, dy: b.u * 0.06), u = b.u, type: (String, Double) -> Board.Item = { Board.Item(text: $0, font: look, size: u * $1, color: ink, lines: 2, name: "Text", gap: u * 0.03) }, t = b.stack(CGRect(x: i.minX, y: i.minY, width: i.width, height: box.height * 0.24), .centre, .top, [type(b.w.title, 0.085).with { $0.caps = true; $0.flex = true }, type(b.w.kicker, 0.032)])
        func dashes(_ y: Double) { for k in 0..<24 { b.rect(CGRect(x: i.minX + i.width * Double(k) / 24, y: y, width: i.width / 40, height: b.u * 0.004), ink.faded(0.6)) } }
        dashes(t.maxY + b.u * 0.045); let low = box.maxY - b.u * 0.24, y0 = t.maxY + b.u * 0.08, rows = b.w.items.prefix(6).map { $0.split(separator: "=").map { $0.trimmingCharacters(in: .whitespaces) } }, pitch = min((low - y0) / Double(max(rows.count, 1)), b.u * 0.11); for (k, r) in rows.enumerated() { let y = y0 + pitch * Double(k); b.put(type(r[0], 0.036).with { $0.lines = 1 }, CGRect(x: i.minX, y: y, width: i.width * 0.74, height: pitch), .left); b.put(type(r.count > 1 ? r[1] : "✓", 0.036).with { $0.lines = 1 }, CGRect(x: i.minX + i.width * 0.76, y: y, width: i.width * 0.24, height: pitch), .right) }
        dashes(low + b.u * 0.01); b.put(type("TOTAL", 0.045), CGRect(x: i.minX, y: low + b.u * 0.03, width: i.width * 0.4, height: b.u * 0.08), .left); b.put(type(b.w.big, 0.045), CGRect(x: i.minX + i.width * 0.4, y: low + b.u * 0.03, width: i.width * 0.6, height: b.u * 0.08), .right); b.put(type(b.w.sub, 0.028), CGRect(x: i.minX, y: low + b.u * 0.12, width: i.width, height: b.u * 0.09)); b.tilt(from: n, b.flip ? -2 : 2, around: CGPoint(x: b.W / 2, y: b.H / 2)); _ = s
    }
    static func flowerType(_ b: inout Board) {
        let g = b.pal.paper, s = b.safe; b.back = .color(g)
        for (x, y, d, c, k) in [(0.08, 0.06, 0.42, b.pal.pop, 7), (0.95, 0.14, 0.3, b.pal.soft, 6), (0.03, 0.9, 0.32, b.pal.soft, 8), (0.92, 0.94, 0.5, b.pal.pop.mixed(b.pal.soft, 0.4), 7), (0.7, 0.03, 0.14, b.pal.pop.mixed(b.pal.soft, 0.4), 5), (0.3, 0.98, 0.16, b.pal.pop, 5)] { b.shape(.flower, b.square(b.W * x, b.H * y, b.u * d), c, points: k, turn: Double(b.turn % 7) * 9); b.shape(.circle, b.square(b.W * x, b.H * y, b.u * d * 0.26), c.far(b.pal.soft) < 0.1 ? b.pal.pop : b.pal.soft) }
        b.stack(CGRect(x: s.minX + b.u * 0.03, y: b.H * (b.wide ? 0.2 : 0.24), width: s.width - b.u * 0.06, height: b.H * (b.wide ? 0.6 : 0.5)), .centre, .middle, [b.kicker(g), b.title(g, 0.15, 4), b.sub(g, 0.036, 3), b.pill(g)])
    }
    static func blobs(_ b: inout Board) {
        let g = b.pal.soft, c = b.pal.pop, s = b.safe; b.back = .color(g); b.shape(.blob, b.square(b.W * 0.96, b.H * 0.05, b.u * 0.86), c, points: 6, seed: 2 + b.turn % 11); b.shape(.blob, b.square(b.W * 0.02, b.H * 0.97, b.u * 0.74), b.pal.paper.far(g) > 0.08 ? b.pal.paper : b.pal.ink, points: 7, seed: 5 + b.turn % 7); b.shape(.ring, b.square(b.W * 0.14, b.H * 0.16, b.u * 0.13), c); b.shape(.circle, b.square(b.W * 0.88, b.H * 0.83, b.u * 0.07), c)
        b.stack(CGRect(x: s.minX, y: b.H * 0.27, width: s.width * (b.wide ? 0.7 : 1), height: b.H * (b.wide ? 0.56 : 0.46)), .left, .middle, [b.kicker(g), b.title(g, 0.15, 3), b.sub(g, 0.038, 3), b.pill(g)])
    }
    static func schedule(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.deep, s = b.safe, c = b.patch(g), rows = b.w.items.prefix(6).map { $0.split(separator: "=").map { $0.trimmingCharacters(in: .whitespaces) } }, left = b.wide ? s.width * 0.38 : s.width; b.back = .color(g)
        let t = b.stack(CGRect(x: s.minX, y: s.minY, width: left, height: b.wide ? s.height : b.H * 0.26), .left, b.wide ? .middle : .top, [b.kicker(g), b.title(g, 0.125, b.wide ? 4 : 2), b.wide ? b.sub(g, 0.034, 3) : b.small("", g)]), box = b.wide ? CGRect(x: s.minX + s.width * 0.46, y: s.minY, width: s.width * 0.54, height: s.height) : CGRect(x: s.minX, y: t.maxY + b.u * 0.07, width: s.width, height: s.maxY - t.maxY - b.u * 0.14), pitch = min(box.height / Double(max(rows.count, 1)), b.u * (rows.count < 5 ? 0.21 : 0.17)), names = rows.map { $0.count > 1 ? $0[1] : "" }
        let times = rows.map { b.fit(b.small($0[0], c, b.story ? 0.043 : 0.038), width: box.width * 0.25).spec.fontSize }.min() ?? 30, texts = names.map { b.fit(b.small($0, g, b.story ? 0.05 : 0.044), width: box.width * 0.62).spec.fontSize }.min() ?? 30
        let y0 = box.minY + (box.height - pitch * Double(rows.count)) * (b.wide ? 0.5 : 0.25); for (n, r) in rows.enumerated() { let y = y0 + pitch * Double(n), tag = CGRect(x: box.minX, y: y + pitch * 0.15, width: box.width * 0.3, height: pitch * 0.7); b.rect(tag, c, corner: tag.height * 0.3); b.put(b.small(r[0], c).with { $0.size = times }, tag.insetBy(dx: b.u * 0.012, dy: 0)); b.put(b.small(names[n], g).with { $0.size = texts }, CGRect(x: tag.maxX + b.u * 0.04, y: y, width: box.maxX - tag.maxX - b.u * 0.04, height: pitch), .left) }
        if !b.wide { b.stack(s, .left, .bottom, [b.site(g)]) }
    }
}
