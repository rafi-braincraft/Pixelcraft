import CoreGraphics
import Foundation

/// Designs around a few points or times.
nonisolated extension Layouts {
    static func listPhoto(_ b: inout Board) {
        let g = b.flip ? b.pal.paper : b.deep, s = b.safe, rows = Array(b.w.items.prefix(5)); b.back = .color(g)
        if b.wide { b.photo(b.r(0.58, 0, 1, 1), on: g); let t = b.stack(CGRect(x: b.m, y: b.m, width: b.W * 0.48, height: b.H * 0.32), .left, .top, [b.kicker(g), b.title(g, 0.11, 2)]); b.list(CGRect(x: b.m, y: t.maxY + b.u * 0.06, width: b.W * 0.47, height: b.H - b.m - t.maxY - b.u * 0.06), rows, on: g, mark: .sparkle, size: 0.042); return }
        let cut = b.H * (b.story ? 0.38 : 0.34); b.photo(CGRect(x: 0, y: 0, width: b.W, height: cut), on: g); let t = b.stack(CGRect(x: s.minX, y: cut + b.u * 0.065, width: s.width, height: b.H * 0.17), .left, .top, [b.kicker(g), b.title(g, 0.1, 2)])
        b.list(CGRect(x: s.minX, y: t.maxY + b.u * 0.05, width: s.width, height: s.maxY - t.maxY - b.u * 0.05), rows, on: g, mark: b.turn % 3 == 0 ? .number : .sparkle, size: 0.04)
    }
    static func tiles(_ b: inout Board) {
        let g = b.pal.paper, s = b.safe, rows = Array(b.w.items.prefix(6)), n = rows.count, across = b.wide ? (n > 4 ? 3 : 2) : n > 4 ? 2 : n == 4 ? 2 : 1, down = Int((Double(n) / Double(across)).rounded(.up)), k = b.u * 0.025
        let head = b.wide ? CGRect(x: s.minX, y: s.minY, width: s.width * 0.34, height: s.height) : CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * (b.story ? 0.22 : 0.24)), t = b.stack(head, .left, b.wide ? .middle : .top, [b.kicker(g), b.title(g, 0.105, b.wide ? 4 : 2)] + (b.wide ? [b.sub(g, 0.034, 3)] : []))
        let area = b.wide ? CGRect(x: s.minX + s.width * 0.4, y: s.minY, width: s.width * 0.6, height: s.height) : CGRect(x: s.minX, y: t.maxY + b.u * 0.06, width: s.width, height: min(s.maxY - t.maxY - b.u * 0.06, b.H * 0.62)), w = (area.width - k * Double(across - 1)) / Double(across), h = (area.height - k * Double(down - 1)) / Double(max(down, 1)), tone = [b.pal.soft, b.pal.pop]
        let last = n % across, size = rows.map { b.fit(b.small($0, g, 0.05).with { $0.lines = 3 }, width: w - b.u * 0.09).spec.fontSize }.min() ?? 30, side = h < max(w * 0.42, b.u * 0.28)
        for (i, r) in rows.enumerated() {
            let full = last != 0 && i == n - 1 && across == 2, x = i % across, y = i / across, box = CGRect(x: area.minX + Double(x) * (w + k), y: area.minY + Double(y) * (h + k), width: full ? area.width : w, height: h), c = tone[(x + y) % 2]; b.rect(box, c, corner: b.u * 0.035); let number = Item(b, "\(i + 1)", c)
            if side { b.put(number, CGRect(x: box.minX + b.u * 0.04, y: box.minY, width: b.u * 0.09, height: h), .left); b.put(b.small(r, c).with { $0.size = size; $0.lines = 3; $0.loose = 0.02 }, CGRect(x: box.minX + b.u * 0.15, y: box.minY + b.u * 0.02, width: box.width - b.u * 0.19, height: h - b.u * 0.04), .left) }
            else { b.stack(box.insetBy(dx: b.u * 0.045, dy: b.u * 0.045), .left, .top, [number]); b.stack(box.insetBy(dx: b.u * 0.045, dy: b.u * 0.045), .left, .bottom, [b.small(r, c).with { $0.size = size; $0.lines = 3; $0.loose = 0.02 }]) }
        }
        func Item(_ b: Board, _ s: String, _ c: RGBA) -> Board.Item { Board.Item(text: s, font: b.look.head, size: b.u * 0.085, color: b.accent(c), name: "Number") }
    }
    static func timeline(_ b: inout Board) {
        let g = b.flip ? b.pal.soft : b.pal.paper, s = b.safe, c = b.accent(g), rows = b.w.items.prefix(6).map { $0.split(separator: "=").map { $0.trimmingCharacters(in: .whitespaces) } }; b.back = .color(g)
        let t = b.stack(b.wide ? CGRect(x: s.minX, y: s.minY, width: s.width * 0.36, height: s.height) : CGRect(x: s.minX, y: s.minY, width: s.width, height: b.H * 0.24), b.wide ? .left : .centre, b.wide ? .middle : .top, [b.kicker(g), b.title(g, 0.12, b.wide ? 4 : 2), b.sub(g, 0.032, 2)]), box = b.wide ? CGRect(x: s.minX + s.width * 0.46, y: s.minY, width: s.width * 0.54, height: s.height) : CGRect(x: s.minX, y: t.maxY + b.u * 0.07, width: s.width, height: s.maxY - t.maxY - b.u * 0.07), pitch = min(box.height / Double(max(rows.count, 1)), b.u * 0.19), y0 = box.minY + (box.height - pitch * Double(rows.count)) / 2, x = box.minX + box.width * 0.36
        let a = rows.map { b.fit(b.small($0[0], g, b.story ? 0.05 : 0.044), width: box.width * 0.29).spec.fontSize }.min() ?? 30, e = rows.map { b.fit(b.small($0.count > 1 ? $0[1] : "", g, b.story ? 0.05 : 0.044), width: box.width * 0.55).spec.fontSize }.min() ?? 30
        b.rect(CGRect(x: x - b.u * 0.002, y: y0 + pitch / 2, width: b.u * 0.004, height: pitch * Double(max(rows.count - 1, 0))), c, opacity: 0.6)
        for (n, r) in rows.enumerated() { let y = y0 + pitch * Double(n); b.shape(.circle, b.square(x, y + pitch / 2, b.u * 0.034), c); b.shape(.circle, b.square(x, y + pitch / 2, b.u * 0.016), g); b.put(b.small(r[0], g).with { $0.size = a; $0.color = c }, CGRect(x: box.minX, y: y, width: box.width * 0.31, height: pitch), .right); b.put(b.small(r.count > 1 ? r[1] : "", g).with { $0.size = e }, CGRect(x: x + box.width * 0.06, y: y, width: box.width * 0.57, height: pitch), .left) }
    }
    static func reviewBig(_ b: inout Board) {
        let g = b.flip ? b.pal.pop : b.pal.paper, s = b.safe, c = b.accent(g); b.back = .color(g)
        for i in 0..<5 { b.shape(.star, b.square(s.minX + b.u * (0.04 + Double(i) * 0.095), s.minY + b.u * 0.05, b.u * 0.08), c) }
        let d = b.u * 0.17; b.stack(CGRect(x: s.minX, y: s.minY + b.u * 0.17, width: s.width, height: s.height - b.u * 0.42), .left, .middle, [b.title(g, 0.12, 7)]); b.photo(b.square(s.minX + d / 2, s.maxY - d / 2, d), on: g, frame: .circle); b.stack(CGRect(x: s.minX + d * 1.25, y: s.maxY - d, width: s.width - d * 1.25, height: d), .left, .middle, [b.sub(g, 0.036, 2).with { $0.font = b.look.strong; $0.loose = 0 }, b.site(g, 0.026).with { $0.gap = b.u * 0.02 }])
    }
    static func reviewPhoto(_ b: inout Board) {
        let g = b.pal.soft, s = b.safe; b.back = .color(g)
        let box = b.wide ? b.r(0, 0, 0.42, 1) : CGRect(x: 0, y: 0, width: b.W, height: b.H * (b.story ? 0.5 : 0.44)); b.photo(box, on: g); let area = b.wide ? CGRect(x: b.W * 0.48, y: s.minY, width: s.maxX - b.W * 0.48, height: s.height) : CGRect(x: s.minX, y: box.maxY + b.u * 0.05, width: s.width, height: s.maxY - box.maxY - b.u * 0.05)
        for i in 0..<5 { b.shape(.star, b.square(area.minX + b.u * (0.03 + Double(i) * 0.065), area.minY + b.u * 0.03, b.u * 0.055), b.accent(g)) }; b.stack(CGRect(x: area.minX, y: area.minY + b.u * 0.1, width: area.width, height: area.height - b.u * 0.1), .left, .middle, [b.title(g, 0.085, 6), b.sub(g, 0.032, 2).with { $0.font = b.look.strong; $0.gap = b.u * 0.045 }])
    }
}
