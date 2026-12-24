import CoreGraphics
import UIKit

/// The words and pictures of a template.
nonisolated struct Words: Hashable, Sendable {
    var kicker = "", title = "", sub = "", cta = "", big = ""
    var items: [String] = []
    var things: [String] = [], scenes: [String] = []
}

/// Where a template is built: a canvas with colours, fonts and words, and ways to put them together that keep everything inside its place.
nonisolated struct Board {
    enum Side { case left, centre, right }
    enum Anchor { case top, middle, bottom }

    let W: Double, H: Double, pages: Int
    let pal: Palette, look: Look, w: Words
    /// Different for every template, for small choices such as which side a picture is on.
    let turn: Int
    var back = Fill.color(.white)
    var layers: [Layer] = []

    init(size: CGSize, pages: Int = 1, palette: Palette, look: Look, words: Words, turn: Int) {
        W = size.width; H = size.height; self.pages = pages; pal = palette; self.look = look; w = words; self.turn = turn
        back = .color(palette.paper)
    }

    // MARK: Places

    /// The width of one page.
    var page: Double { W / Double(pages) }
    var u: Double { min(page, H) }
    var ratio: Double { page / H }
    var wide: Bool { ratio > 1.25 }
    var story: Bool { ratio < 0.62 }
    var flip: Bool { turn.isMultiple(of: 2) }
    var m: Double { u * 0.075 }
    var all: CGRect { CGRect(x: 0, y: 0, width: W, height: H) }
    /// Inside the margins. Stories keep clear of the buttons apps lay over them.
    var safe: CGRect { all.insetBy(dx: m, dy: story ? H * 0.085 : m) }
    /// A rectangle in parts of the canvas.
    func r(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> CGRect { CGRect(x: W * x0, y: H * y0, width: W * (x1 - x0), height: H * (y1 - y0)) }
    /// A square around a point, both in canvas pixels.
    func square(_ x: Double, _ y: Double, _ side: Double) -> CGRect { CGRect(x: x - side / 2, y: y - side / 2, width: side, height: side) }

    // MARK: Colours

    /// The darkest and the lightest colour at hand.
    var deep: RGBA { let d = pal.paper.luminance < pal.ink.luminance ? pal.paper : pal.ink; return d.luminance > 0.12 ? d.mixed(.black, 0.5) : d }
    var pale: RGBA { let l = pal.paper.luminance > pal.ink.luminance ? pal.paper : pal.ink; return l.luminance < 0.8 ? l.mixed(.white, 0.6) : l }
    /// A colour to write with.
    func read(_ on: RGBA) -> RGBA {
        for c in [pal.ink, pal.paper, pal.on] where c.contrast(on) >= 4.5 { return c }
        return RGBA(hex: "111111")!.contrast(on) > RGBA.white.contrast(on) ? RGBA(hex: "111111")! : .white
    }
    /// The strong colour where it can be read, for a few larger words.
    func accent(_ on: RGBA) -> RGBA { [pal.pop, pal.soft].first { $0.contrast(on) >= 3.2 } ?? read(on) }
    /// The strong colour where it stands out, for areas.
    func patch(_ on: RGBA) -> RGBA { [pal.pop, pal.soft, pal.ink].first { $0.far(on) > 0.28 } ?? read(on) }
    /// The two colours of a drawn picture on a ground.
    func tints(_ on: RGBA) -> (RGBA, RGBA) {
        let all = [pal.pop, pal.soft, pal.ink, pal.paper, RGBA(hex: "E4572E")!]
        // Bright colours make better things than near black ones.
        let a = all.first { $0.far(on) > 0.3 && $0.luminance > 0.1 && $0.luminance < 0.9 } ?? all.first { $0.far(on) > 0.3 } ?? pal.pop
        let b = all.first { $0.far(a) > 0.3 && $0.far(on) > 0.2 } ?? pal.ink
        return (a, b)
    }

    // MARK: Shapes and pictures

    mutating func shape(_ kind: ShapeSpec.Kind, _ box: CGRect, _ fill: Fill, points: Int = 7, amount: Double = 0.35, seed: Int = 1, turn: Double = 0, opacity: Double = 1, corner: Double = 0) {
        var l = Layer.shape(ShapeSpec(kind: kind, fill: fill, points: points, randomness: amount, seed: seed), center: CGPoint(x: box.midX, y: box.midY), size: box.size)
        l.rotation = turn * .pi / 180; l.opacity = opacity; l.cornerRadius = corner
        layers.append(l)
    }
    mutating func shape(_ kind: ShapeSpec.Kind, _ box: CGRect, _ c: RGBA, points: Int = 7, amount: Double = 0.35, seed: Int = 1, turn: Double = 0, opacity: Double = 1) { shape(kind, box, .color(c), points: points, amount: amount, seed: seed, turn: turn, opacity: opacity) }
    /// `corner` in canvas pixels.
    mutating func rect(_ box: CGRect, _ c: RGBA, corner: Double = 0, turn: Double = 0, opacity: Double = 1, shadow: Bool = false) {
        shape(.rectangle, box, .color(c), turn: turn, opacity: opacity, corner: corner / max(min(box.width, box.height), 1))
        if shadow { lift() }
    }
    mutating func outline(_ box: CGRect, _ c: RGBA, _ width: Double, kind: ShapeSpec.Kind = .rectangle, corner: Double = 0, turn: Double = 0) {
        shape(kind, box, .transparent, turn: turn, corner: corner / max(min(box.width, box.height), 1))
        let n = layers.count - 1
        layers[n].border.enabled = true; layers[n].border.color = c; layers[n].border.width = width / max(min(box.width, box.height), 1)
    }
    mutating func rule(_ x: Double, _ y: Double, _ length: Double, _ c: RGBA, _ thick: Double? = nil) { rect(CGRect(x: x, y: y, width: length, height: thick ?? max(u * 0.003, 2)), c) }
    /// From clear to `c`, downwards or upwards.
    mutating func fade(_ box: CGRect, _ c: RGBA, _ alpha: Double = 0.88, up: Bool = false) {
        let stops = [c.faded(0), c.faded(alpha * 0.72), c.faded(alpha)]
        shape(.rectangle, box, .gradient(GradientFill(colors: up ? stops.reversed() : stops, angle: 90)))
        layers[layers.count - 1].name = "Shade"
    }
    /// A photo on the right that melts into the colour on its left, which keeps a face clear of the words.
    mutating func sidePhoto(_ c: RGBA, from x: Double = 0.34) {
        photo(r(x, 0, 1, 1))
        shape(.rectangle, r(x - 0.005, 0, x + 0.3, 1), .gradient(GradientFill(colors: [c, c.faded(0.72), c.faded(0)], angle: 0)))
        layers[layers.count - 1].name = "Shade"
    }
    /// A soft shadow for the newest layer.
    mutating func lift(_ strength: Double = 0.28) {
        let n = layers.count - 1
        guard n >= 0 else { return }
        layers[n].shadow = ShadowStyle(mode: .drop, opacity: strength, blur: 0.035, offsetX: 0, offsetY: 0.02)
    }

    /// A place for a photo that fills it.
    /// `calm`: words will lie on it, so rather a view than a face.
    mutating func photo(_ box: CGRect, _ n: Int = 0, on ground: RGBA? = nil, calm: Bool = false, corner: Double = 0, frame: ShapeSpec.Kind? = nil, turn: Double = 0, border: RGBA? = nil, borderWidth: Double = 0.012, shadow: Bool = false) {
        let (a, b) = tints(ground ?? pal.paper), id: String
        if w.scenes.isEmpty {
            let t = w.things.isEmpty ? "vase" : w.things[n % w.things.count]
            id = "art:\(t)@\(TemplateArt.studio(near: a.luminance > 0.75 ? pal.soft : pal.soft.mixed(.white, 0.35), n + self.turn))\(box.width > box.height * 1.1 ? "~w" : ""):\(a.hex.dropFirst()):\(b.hex.dropFirst())"
        } else {
            let views = calm ? w.scenes.filter { ArtScene(rawValue: $0) != nil } : [], from = views.isEmpty ? w.scenes : views
            var s = from[n % from.count]
            // A second look at the same person or thing gets another wall behind it.
            if ArtThing(rawValue: s) != nil { s += "@" + TemplateArt.studio(near: pal.soft.mixed(.white, 0.3), n + self.turn) + (box.width > box.height * 1.1 ? "~w" : "") }
            id = "art:\(s):\(a.hex.dropFirst()):\(b.hex.dropFirst())"
        }
        var l = Layer(name: "Photo", content: .image(id), center: CGPoint(x: box.midX, y: box.midY), size: box.size)
        l.replaceable = true; l.fit = .fill; l.cornerRadius = min(corner / max(min(box.width, box.height), 1), 0.5); l.frameShape = frame; l.rotation = turn * .pi / 180
        if let border { l.border = BorderStyle(enabled: true, color: border, width: borderWidth) }
        layers.append(l)
        if shadow { lift() }
    }
    /// A place for a cut-out thing. It keeps its shape inside the box and stands on the lower edge if `floor` is on.
    mutating func thing(_ box: CGRect, _ n: Int = 0, on ground: RGBA? = nil, turn: Double = 0, outline: RGBA? = nil, floor: Bool = true, shadow: Bool = true, reflect: Bool = false) {
        let (a, b) = tints(ground ?? pal.paper), t = w.things.isEmpty ? "vase" : w.things[n % w.things.count], full = ArtThing(rawValue: t)?.size ?? CGSize(width: 1, height: 1)
        let k = min(box.width / full.width, box.height / full.height), s = CGSize(width: full.width * k, height: full.height * k)
        var l = Layer(name: "Photo", content: .image("art:\(t):\(a.hex.dropFirst()):\(b.hex.dropFirst())"), center: CGPoint(x: box.midX, y: floor ? box.maxY - s.height / 2 : box.midY), size: s)
        l.replaceable = true; l.rotation = turn * .pi / 180
        if shadow { l.shadow = ShadowStyle(mode: .drop, opacity: 0.3, blur: 0.035, offsetX: 0.012, offsetY: 0.03) }
        if let outline { l.outline = OutlineStyle(enabled: true, color: outline, width: 0.022, smoothness: 0.6) }
        l.reflection.enabled = reflect
        layers.append(l)
    }
    /// One of the app's studios behind everything.
    mutating func studio(_ name: String) { back = .image("art:set:\(name):\(Int(W))x\(Int(H))") }

    /// Turns everything added since `n` around a point as one piece.
    mutating func tilt(from n: Int, _ degrees: Double, around p: CGPoint) {
        let a = degrees * .pi / 180, s = sin(a), c = cos(a)
        for i in n..<layers.count {
            let x = layers[i].center.x - p.x, y = layers[i].center.y - p.y
            layers[i].center = CGPoint(x: p.x + x * c - y * s, y: p.y + x * s + y * c); layers[i].rotation += a
        }
    }

    // MARK: Words

    /// A piece of text that is made to fit when it is placed.
    struct Item {
        var text: String, font: String
        /// The largest size, in canvas pixels.
        var size: Double, color: RGBA
        var caps = false, track = 0.0, lines = 1, back: RGBA?, name = "Text"
        /// Space above it.
        var gap = 0.0
        /// Headlines give way first when there is little room.
        var flex = false
        /// Extra space between lines of running text.
        var loose = 0.0
        var stroke: RGBA?, strokeWidth = 0.1, glow: RGBA?, gradient: GradientFill?

        func with(_ f: (inout Item) -> Void) -> Item { var i = self; f(&i); return i }
        func tinted(_ c: RGBA) -> Item { with { $0.color = c } }
        func saying(_ s: String) -> Item { with { $0.text = s } }
        func gapped(_ g: Double) -> Item { with { $0.gap = g } }
    }

    /// Stories are tall and are read on a phone, so that small words can be larger there.
    private var more: Double { story ? 1.2 : ratio < 0.7 && pages == 1 ? 1.08 : 1 }
    func kicker(_ on: RGBA, _ size: Double = 0.03) -> Item { Item(text: w.kicker, font: look.strong, size: u * size * more, color: accent(on), caps: true, track: 0.16, name: "Kicker", gap: u * 0.03) }
    func title(_ on: RGBA, _ size: Double = 0.13, _ lines: Int = 3) -> Item { Item(text: w.title, font: look.head, size: u * size * (story ? 1.12 : 1), color: read(on), caps: look.caps, track: look.track, lines: lines, name: "Title", gap: u * 0.042, flex: true) }
    func script(_ s: String, _ on: RGBA, _ size: Double = 0.09) -> Item { Item(text: s, font: look.script, size: u * size, color: accent(on), lines: 2, name: "Script", gap: u * 0.04) }
    func sub(_ on: RGBA, _ size: Double = 0.036, _ lines: Int = 4) -> Item { Item(text: w.sub, font: look.body, size: u * size * more, color: read(on).mixed(on, 0.1), lines: lines, name: "Text", gap: u * 0.045, loose: 0.1) }
    func pill(_ on: RGBA, _ size: Double = 0.034) -> Item { let c = patch(on); return Item(text: w.cta, font: look.strong, size: u * size * more, color: read(c), back: c, name: "Button", gap: u * 0.05) }
    func big(_ on: RGBA, _ size: Double = 0.3) -> Item { Item(text: w.big, font: look.head, size: u * size, color: accent(on), caps: look.caps, track: look.track, name: "Number", gap: u * 0.03, flex: true) }
    func small(_ s: String, _ on: RGBA, _ size: Double = 0.028) -> Item { Item(text: s, font: look.strong, size: u * size * more, color: read(on), name: "Text", gap: u * 0.03) }
    func brand(_ on: RGBA, _ size: Double = 0.03) -> Item { small("Your Brand", on, size).with { $0.name = "Brand" } }
    func site(_ on: RGBA, _ size: Double = 0.026) -> Item { Item(text: turn % 3 == 0 ? "@yourbrand" : "yourbrand.com", font: look.strong, size: u * size * more, color: read(on), track: 0.02, name: "Link", gap: u * 0.03) }

    struct Fitted {
        var spec: TextSpec, size: CGSize
        /// From the edges of the layer to the letters.
        var top: Double, bottom: Double, side: Double
        /// How far letters like g and p reach below the last line.
        var hang = 0.0
        var ink: Double { size.height - top - bottom }
    }

    /// The font's own measures for one point of size.
    private struct Metric { var line: Double, down: Double, cap: Double, tall: Double, under: Double, hang: Double }
    private static let metrics = Metrics()
    private final class Metrics: @unchecked Sendable {
        private var store: [String: Metric] = [:]
        private let lock = NSLock()
        func of(_ name: String) -> Metric {
            lock.lock(); defer { lock.unlock() }
            if let m = store[name] { return m }
            let f = UIFont(name: name, size: 100) ?? .systemFont(ofSize: 100, weight: .bold), g = CTFontCreateWithName(name as CFString, 100, nil)
            // Measured from the letters themselves: some fonts give wrong numbers.
            func box(_ letter: UniChar) -> CGRect {
                var glyph = CGGlyph(), c = letter
                return CTFontGetGlyphsForCharacters(g, &c, &glyph, 1) ? CTFontGetBoundingRectsForGlyphs(g, .default, &glyph, nil, 1) : CGRect(x: 0, y: 0, width: 50, height: f.capHeight)
            }
            let cap = box(72).maxY
            let m = Metric(line: f.lineHeight / 100, down: -f.descender / 100, cap: cap / 100, tall: max(cap, box(100).maxY) / 100, under: max(f.leading, 0) / 100, hang: max(-box(103).minY, -box(121).minY, 0) / 100)
            store[name] = m
            return m
        }
    }

    /// Breaks and sizes the words of an item so that they fill the width as well as they can.
    func fit(_ i: Item, width: Double, scale: Double = 1) -> Fitted {
        let caps = i.caps, k = Self.metrics.of(i.font), attributes: [NSAttributedString.Key: Any] = [.font: UIFont(name: i.font, size: 100) ?? .systemFont(ofSize: 100, weight: .bold), .kern: i.track * 100]
        func long(_ s: String) -> Double { NSAttributedString(string: caps ? s.uppercased() : s, attributes: attributes).size().width }
        let words = i.text.split(separator: " ").map(String.init), widths = words.map(long), space = long(" "), n = words.count
        // The outer space of the layer counts for a button, not for plain text.
        let room = width, edge = i.back == nil ? 0 : 1.38 * 100
        var from = [0]; for x in widths { from.append(from.last! + Int((x * 1000).rounded())) }
        func span(_ a: Int, _ b: Int) -> Double { Double(from[b] - from[a]) / 1000 + space * Double(b - a - 1) }
        var best: (size: Double, breaks: [Int]) = (0, [0, n])
        // cost[l][e]: the widest line when the first e words take l lines.
        var cost = [[Double]](repeating: [Double](repeating: .infinity, count: n + 1), count: max(i.lines, 1) + 1), at = [[Int]](repeating: [Int](repeating: 0, count: n + 1), count: max(i.lines, 1) + 1)
        cost[0][0] = 0
        if n > 0 {
            for l in 1...max(min(i.lines, n), 1) {
                for e in l...n { for s in (l - 1)..<e where cost[l - 1][s] < .infinity { let c = max(cost[l - 1][s], span(s, e)); if c < cost[l][e] - 0.001 { cost[l][e] = c; at[l][e] = s } } }
                let size = min(i.size * scale, room / (cost[l][n] + edge) * 100)
                if size > best.size * 1.04 { var b = [n], e = n; for q in stride(from: l, to: 0, by: -1) { e = at[q][e]; b.insert(e, at: 0) }; best = (size, b) }
            }
        } else { best = (i.size, [0, 0]) }
        var s = TextSpec()
        s.text = zip(best.breaks, best.breaks.dropFirst()).map { words[$0..<$1].joined(separator: " ") }.joined(separator: "\n")
        s.fontName = i.font; s.fontSize = (best.size * 10).rounded(.down) / 10; s.color = i.color; s.allCaps = caps; s.letterSpacing = i.track; s.background = i.back
        s.strokeColor = i.stroke; if i.stroke != nil { s.strokeWidth = i.strokeWidth }; s.glow = i.glow; s.gradient = i.gradient
        // Headlines are set tight, running text gets air.
        let least = (caps ? k.cap : k.tall) + k.down - 0.06, ideal = caps ? k.cap * 1.2 : 1.0
        let pitch = best.breaks.count > 2 || i.loose == 0 ? max((max(least, min(ideal, k.line + k.under)) - k.under) / k.line, 0.5) : 1
        if i.loose > 0 { s.lineSpacing = i.loose } else if pitch < 0.995 { s.lineSpacing = pitch - 1 }
        let size = ContentDrawing.measure(s), pad = ContentDrawing.padding(s), f = s.fontSize
        if i.back != nil { return Fitted(spec: s, size: size, top: f * 0.08, bottom: f * 0.08, side: f * 0.08) }
        // Counted from the bottom of a single line up: some fonts leave more room above the first line than they say.
        var one = s; one.text = "H"
        let under = pad + f * (k.down + k.under), top = (best.breaks.count > 2 ? ContentDrawing.measure(one).height : size.height) - under - f * k.cap
        let last = s.text.split(separator: "\n").last ?? ""
        return Fitted(spec: s, size: size, top: top, bottom: under, side: pad, hang: !caps && last.contains { "gjpqyQ".contains($0) } ? f * k.hang : 0)
    }

    /// Puts items under each other inside a box and returns where the letters are. Nothing leaves the box: if there is too little room, everything gets smaller.
    @discardableResult
    mutating func stack(_ box: CGRect, _ side: Side = .left, _ anchor: Anchor = .top, _ items: [Item]) -> CGRect {
        let list = items.filter { !$0.text.isEmpty }
        guard !list.isEmpty, box.width > 1, box.height > 1 else { return CGRect(x: box.minX, y: box.minY, width: 0, height: 0) }
        var fits: [Fitted] = [], gaps: [Double] = [], total = 0.0, k = 1.0
        for _ in 0..<40 {
            let rest = k > 0.62 ? 1 - (1 - k) * 0.35 : k * 1.4
            fits = list.map { fit($0, width: box.width, scale: $0.flex ? k : rest) }
            gaps = list.enumerated().map { $0.offset == 0 ? 0 : max($0.element.gap * rest, fits[$0.offset - 1].hang + $0.element.gap * rest * 0.55) }
            total = fits.reduce(0) { $0 + $1.ink } + gaps.reduce(0, +)
            if total <= box.height { break }
            k *= 0.94
        }
        var y = switch anchor { case .top: box.minY; case .middle: box.midY - total / 2; case .bottom: box.maxY - total }
        var used = CGRect.null
        for (n, f) in fits.enumerated() {
            y += gaps[n]
            let wide = f.size.width - f.side * 2 - list[n].track * f.spec.fontSize
            let x = switch side { case .left: box.minX; case .centre: box.midX - wide / 2; case .right: box.maxX - wide }
            var spec = f.spec; spec.alignment = side == .left ? .left : side == .centre ? .center : .right
            layers.append(.text(spec, center: CGPoint(x: x - f.side + f.size.width / 2, y: y - f.top + f.size.height / 2), name: list[n].name))
            used = used.union(CGRect(x: x, y: y, width: wide, height: f.ink))
            y += f.ink
        }
        return used
    }
    @discardableResult
    mutating func put(_ i: Item, _ box: CGRect, _ side: Side = .centre, _ anchor: Anchor = .middle) -> CGRect { stack(box, side, anchor, [i]) }

    /// Rows of points with a mark in front of each.
    mutating func list(_ box: CGRect, _ rows: [String], on ground: RGBA, mark: ListMark = .tick, size: Double = 0.036, spread: Bool = true) {
        guard !rows.isEmpty else { return }
        // Few rows may be larger.
        let size = size * more * (rows.count <= 3 ? 1.18 : 1)
        let c = patch(ground), on = read(c), pitch = min(box.height / Double(rows.count), u * size * (spread ? 3.4 : 2.4)), d = min(pitch * 0.66, u * size * 1.75), start = box.minY + (box.height - pitch * Double(rows.count)) / 2
        // All rows get the size of the longest one.
        let room = box.width - d * 1.45, item = Item(text: "", font: look.strong, size: u * size, color: read(ground), lines: 2, name: "Point", loose: 0.02)
        let least = rows.map { fit(item.saying($0), width: room).spec.fontSize }.min() ?? u * size
        for (n, t) in rows.enumerated() {
            let y = start + pitch * (Double(n) + 0.5), dot = square(box.minX + d / 2, y, d)
            switch mark {
            case .tick: shape(.circle, dot, c); layers.append(Layer(name: "Tick", content: .symbol("checkmark", on), center: CGPoint(x: dot.midX, y: y), size: CGSize(width: d * 0.6, height: d * 0.6)))
            case .number: shape(.circle, dot, c); put(Item(text: "\(n + 1)", font: look.strong, size: d * 0.56, color: on, name: "Number"), dot)
            case .box: outline(dot.insetBy(dx: d * 0.1, dy: d * 0.1), c, max(d * 0.09, 2), corner: d * 0.16)
            case .sparkle: shape(.sparkle, dot.insetBy(dx: d * 0.08, dy: d * 0.08), c)
            case .dash: rect(CGRect(x: dot.minX, y: y - d * 0.05, width: d * 0.8, height: d * 0.1), c)
            }
            put(item.with { $0.text = t; $0.size = least }, CGRect(x: box.minX + d * 1.45, y: y - pitch / 2, width: room, height: pitch), .left)
        }
    }
    enum ListMark { case tick, number, box, sparkle, dash }

    /// "Name … price" lines of a menu.
    mutating func prices(_ box: CGRect, _ rows: [String], on ground: RGBA, size: Double = 0.04) {
        let pairs = rows.map { r -> (String, String) in let w = r.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }; return (w.first ?? "", w.count > 1 ? w[1] : "") }
        guard !pairs.isEmpty else { return }
        let size = size * more, pitch = min(box.height / Double(pairs.count), u * size * 3), start = box.minY + (box.height - pitch * Double(pairs.count)) / 2
        let name = Item(text: "", font: look.strong, size: min(u * size, pitch * 0.5), color: read(ground), name: "Dish"), cost = name.with { $0.name = "Price"; $0.color = accent(ground) }
        let least = min(pairs.map { fit(name.saying($0.0), width: box.width * 0.72).spec.fontSize }.min() ?? 99, name.size)
        for (n, p) in pairs.enumerated() {
            let row = CGRect(x: box.minX, y: start + pitch * Double(n), width: box.width, height: pitch * 0.9)
            put(name.with { $0.text = p.0; $0.size = least }, CGRect(x: row.minX, y: row.minY, width: row.width * 0.74, height: row.height), .left)
            put(cost.with { $0.text = p.1; $0.size = least }, CGRect(x: row.minX + row.width * 0.76, y: row.minY, width: row.width * 0.24, height: row.height), .right)
            rule(row.minX, row.maxY + pitch * 0.05, row.width, read(ground).faded(0.22))
        }
    }

    /// A small paper strip that seems to hold something.
    mutating func tape(_ x: Double, _ y: Double, _ c: RGBA, _ degrees: Double) { rect(CGRect(x: x - u * 0.09, y: y - u * 0.024, width: u * 0.18, height: u * 0.048), c, turn: degrees, opacity: 0.8) }
    /// A round badge with the big words of the design.
    mutating func badge(_ x: Double, _ y: Double, _ d: Double, _ c: RGBA, kind: ShapeSpec.Kind = .burst, _ small: String = "", turn: Double = 0) {
        let n = layers.count, on = read(c)
        shape(kind, square(x, y, d), c, points: 18, amount: 0.24)
        let i = Item(text: w.big, font: look.head, size: d * 0.36, color: on, caps: look.caps, track: look.track, lines: 2, name: "Number", flex: true)
        stack(square(x, y, d).insetBy(dx: d * 0.17, dy: d * 0.24), .centre, .middle, small.isEmpty ? [i] : [Item(text: small, font: look.strong, size: d * 0.09, color: on, caps: true, track: 0.08, lines: 2), i.gapped(d * 0.05)])
        if turn != 0 { tilt(from: n, turn, around: CGPoint(x: x, y: y)) }
    }
}
