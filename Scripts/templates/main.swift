import UIKit

/// Draws the template designs on contact sheets and checks them, see templates.sh.
@main struct Main {
    static func main() async {
        let a = CommandLine.arguments, fonts = URL(fileURLWithPath: a[1])
        for f in (try? FileManager.default.contentsOfDirectory(at: fonts, includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "ttf" {
            CTFontManagerRegisterFontsForURL(f as CFURL, .process, nil)
        }
        let all = Briefs.designs, what = a[2], rest = Array(a.dropFirst(3))
        print("\(all.count) designs from \(Set(all.map { $0.category + $0.name }).count) texts")
        func size(_ n: Int) -> (Int, Double) { (rest.count > n ? Int(rest[n]) ?? 9 : 9, rest.count > n + 1 ? Double(rest[n + 1]) ?? 300 : 300) }
        switch what {
        case "check": check(all)
        case "letters": letters()
        case "category" where rest.count > 1:
            await sheet(all.filter { $0.category == rest[1] }, rest[0], size(2))
        case "range" where rest.count > 2:
            let from = min(Int(rest[1]) ?? 0, all.count), to = min(Int(rest[2]) ?? 0, all.count)
            await sheet(Array(all[from..<max(from, to)]), rest[0], size(3))
        case "layouts" where rest.count > 1:
            let names = Set(rest[1].split(separator: ",").map(String.init))
            var seen = Set<String>()
            await sheet(all.filter { names.contains($0.layout) && seen.insert($0.layout + $0.format.rawValue).inserted }.sorted { $0.layout < $1.layout }, rest[0], size(2))
        default: print("templates.sh says at its top what it can do.")
        }
    }

    // MARK: Contact sheets

    static func sheet(_ designs: [Design], _ path: String, _ size: (perRow: Int, height: Double)) async {
        let h = size.height, wide = Double(size.perRow) * h * 0.82
        var rows: [[(String, CGImage)]] = [[]], x = 0.0
        for d in designs {
            var p = d.project()
            // The 3D shadow needs the shadow model, which only runs in the app.
            for i in p.layers.indices where p.layers[i].shadow.mode == .soft3D { p.layers[i].shadow.mode = .drop }
            guard let i = await CanvasRenderer.thumbnail(p, maxSide: max(h * p.width / p.height, h)) else { print("not drawn:", d.id); continue }
            let w = h * Double(i.width) / Double(i.height) + 12
            if x + w > wide { rows.append([]); x = 0 }
            rows[rows.count - 1].append(("\(d.name) \(d.layout)", i)); x += w
        }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let all = CGSize(width: wide, height: Double(rows.count) * (h + 26))
        let made = UIGraphicsImageRenderer(size: all, format: f).image { c in
            UIColor(white: 0.55, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: all))
            for (r, row) in rows.enumerated() {
                var x = 6.0
                for (name, i) in row {
                    let w = h * Double(i.width) / Double(i.height), y = Double(r) * (h + 26)
                    UIImage(cgImage: i).draw(in: CGRect(x: x, y: y + 20, width: w, height: h))
                    (name as NSString).draw(at: CGPoint(x: x, y: y + 3), withAttributes: [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.white])
                    x += w + 12
                }
            }
        }
        do { try made.jpegData(compressionQuality: 0.85)?.write(to: URL(fileURLWithPath: path)); print("\(designs.count) designs in \(path)") } catch { print(error.localizedDescription) }
    }

    // MARK: Checks

    static func check(_ all: [Design]) {
        var found: [String: Int] = [:], layouts: [String: Int] = [:]
        func say(_ kind: String, _ d: Design, _ what: String) { found[kind, default: 0] += 1; print(kind, "|", d.id, d.layout, d.format.rawValue, "|", what) }
        if Set(all.map(\.id)).count != all.count { print("Two designs have the same id.") }
        for d in all {
            let p = d.project(), short = min(p.width / Double(p.pages), p.height)
            layouts[d.layout, default: 0] += 1
            for id in p.assetIDs where !TemplateArt.isArt(id) { say("picture missing", d, id) }
            var before: [(box: CGRect, text: String, turn: Double)] = []
            for l in p.layers {
                guard let s = l.text, l.name != "Tape" else { continue }
                if UIFont(name: s.fontName, size: 10) == nil { say("font missing", d, s.fontName) }
                if s.text.isEmpty { say("empty", d, l.name) }
                if s.fontSize < short * 0.0165 { say("tiny", d, "\(s.text.prefix(30)) \(Int(s.fontSize)) of \(Int(short))") }
                if let b = s.background, s.color.contrast(b) < 3 { say("contrast", d, String(s.text.prefix(30))) }
                // The box around the turned text, without its padding.
                let pad = s.background == nil ? ContentDrawing.padding(s) * 2 : 0, w = l.size.width - pad, h = l.size.height - pad
                let c = abs(cos(l.rotation)), n = abs(sin(l.rotation)), size = CGSize(width: w * c + h * n, height: w * n + h * c)
                let box = CGRect(x: l.center.x - size.width / 2, y: l.center.y - size.height / 2, width: size.width, height: size.height)
                if box.minX < -2 || box.maxX > p.width + 2 || box.minY < -h * 0.25 || box.maxY > p.height + h * 0.25 { say("outside", d, String(s.text.prefix(30))) }
                // Letters only, without the air of the font.
                let ink = s.background == nil ? box.insetBy(dx: s.fontSize * 0.05, dy: min(s.fontSize * 0.3, box.height * 0.3)) : box
                for o in before where o.turn == l.rotation && o.box.intersects(ink) {
                    let i = o.box.intersection(ink)
                    if i.width > 6, i.height > s.fontSize * 0.12 { say("overlap", d, "\(s.text.prefix(24)) / \(o.text.prefix(24))") }
                }
                before.append((ink, s.text, l.rotation))
            }
        }
        for m in Mood.allCases {
            for (n, p) in m.palettes.enumerated() where p.ink.contrast(p.paper) < 4.5 || p.on.contrast(p.pop) < 4 || p.ink.contrast(p.soft) < 3 { print("weak palette:", m, n) }
        }
        print("found:", found.isEmpty ? "nothing" : found.map { "\($0.value) × \($0.key)" }.joined(separator: ", "))
        print(layouts.count, "layouts:", layouts.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
    }

    /// Layouts put things right above and below the letters, so the predicted edges have to match what is drawn.
    static func letters() {
        let look = Palette("FFFFFF 000000 000000 FFFFFF EEEEEE")
        for name in Mood.allFonts.sorted() {
            for text in ["HEH", "HEH HEH"] {
                let b = Board(size: CGSize(width: 1000, height: 1000), palette: look, look: Look("\(name) \(name) \(name) \(name) mixed 0"), words: Words(), turn: 0)
                let f = b.fit(Board.Item(text: text, font: name, size: 200, color: .black, lines: 2), width: 480)
                guard let i = ContentDrawing.text(f.spec, size: f.size, scale: 1), let g = ContentDrawing.grayscale(ImageKit.flattened(i, on: CGColor(gray: 1, alpha: 1))), let d = g.dataProvider?.data as Data? else { print(name, "not drawn"); continue }
                let dark = (0..<g.height).filter { y in (0..<g.width).contains { d[y * g.bytesPerRow + $0] < 100 } }
                guard let top = dark.first, let low = dark.last else { continue }
                let above = Double(top) - f.top, below = Double(low + 1) - (f.size.height - f.bottom)
                if abs(above) > 6 || abs(below) > 6 { print("\(name) “\(text)” at \(Int(f.spec.fontSize)): \(Int(above)) above, \(Int(below)) below") }
            }
        }
    }
}
