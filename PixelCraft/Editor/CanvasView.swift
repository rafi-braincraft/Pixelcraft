import SwiftUI

/// The design on screen, with its selection, guides and touches.
struct CanvasView: View {
    let model: EditorModel
    /// Opens the words of a text layer.
    let editText: (UUID) -> Void
    /// Asks for a photo for a template's empty place.
    let fill: (UUID) -> Void

    var body: some View {
        GeometryReader { geo in
            let room = CGSize(width: max(geo.size.width - 28, 40), height: max(geo.size.height - 28, 40))
            let fit = fitted(model.project.size, in: room), scale = fit.width / model.project.width * model.zoom
            let size = CGSize(width: model.project.width * scale, height: model.project.height * scale)
            let origin = CGPoint(x: (geo.size.width - size.width) / 2 + model.pan.width, y: (geo.size.height - size.height) / 2 + model.pan.height)
            ZStack(alignment: .topLeading) {
                Group {
                    if let began = model.playing {
                        TimelineView(.animation) { t in CanvasContent(model: model, scale: scale, time: t.date.timeIntervalSince(began)) }
                    } else { CanvasContent(model: model, scale: scale, time: nil) }
                }
                .frame(width: size.width, height: size.height)
                .clipped()
                .background { Rectangle().fill(.background).shadow(color: .black.opacity(0.16), radius: 10, y: 3) }
                .offset(x: origin.x, y: origin.y)
                if model.playing == nil {
                    CanvasMarks(model: model, origin: origin, scale: scale, size: size)
                    TouchSurface(model: model, origin: origin, scale: scale, editText: editText, fill: fill)
                } else {
                    Color.clear.contentShape(Rectangle()).onTapGesture { model.stop() }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Canvas")
        .accessibilityValue(model.selected.map { "\($0.name) selected" } ?? "\(model.project.layers.count) layers")
    }
}

/// Background and layers, laid out exactly like an export.
struct CanvasContent: View {
    let model: EditorModel
    let scale: Double
    let time: Double?

    var body: some View {
        ZStack(alignment: .topLeading) {
            FillView(fill: model.project.background)
            ForEach(model.project.layers) { l in
                if !l.hidden, let b = model.baked[l.id] {
                    LayerPicture(layer: l, baked: b, scale: scale, move: AnimState.at(l, canvas: model.project.size, time: time))
                }
            }
        }
        .compositingGroup()
    }
}

struct FillView: View {
    let fill: Fill
    var body: some View {
        switch fill {
        case .transparent: Checkerboard()
        case .color(let c): Rectangle().fill(c.color)
        case .gradient(let g): GradientView(gradient: g)
        case .image(let id): AssetImage(id: id)
        }
    }
}

/// Matches `ContentDrawing.drawGradient`, whose ends reach the corners whatever the shape.
struct GradientView: View {
    let gradient: GradientFill
    var body: some View {
        Canvas { ctx, size in
            ctx.withCGContext { ContentDrawing.drawGradient(gradient, in: CGRect(origin: .zero, size: size), $0) }
        }
    }
}

/// A stored picture that fills its frame.
struct AssetImage: View {
    let id: String
    @State private var image: CGImage?
    var body: some View {
        Color.clear
            .overlay { if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() } }
            .clipped()
            .task(id: id) { let id = id; image = await backgroundValue { AssetStore.load(id) } }
    }
}

private struct LayerPicture: View {
    let layer: Layer
    let baked: EditorModel.Baked
    let scale: Double
    let move: AnimState

    var body: some View {
        let w = layer.size.width * scale, h = layer.size.height * scale
        ZStack(alignment: .topLeading) {
            Color.clear
            if let s = baked.shadow { piece(s, w, h) }
            if let r = baked.reflection { piece(r, w, h) }
            piece(baked.content, w, h)
        }
        // Outlines and shadows are larger than the box: they hang over its edges instead of pushing it aside.
        .frame(width: w, height: h, alignment: .topLeading)
        .modifier(Reveal(move: move, size: CGSize(width: w, height: h)))
        .compositingGroup()
        .scaleEffect(x: (layer.flipX ? -1 : 1) * move.scale, y: (layer.flipY ? -1 : 1) * move.scale)
        .rotationEffect(.radians(layer.rotation))
        .opacity(layer.opacity * move.alpha)
        .blendMode(layer.blend.swiftUI)
        .position(x: (layer.center.x + move.dx) * scale, y: (layer.center.y + move.dy) * scale)
    }

    private func piece(_ p: Placed, _ w: Double, _ h: Double) -> some View {
        Image(decorative: p.image, scale: 1).resizable().interpolation(.high)
            .frame(width: p.unitRect.width * w, height: p.unitRect.height * h)
            .offset(x: p.unitRect.minX * w, y: p.unitRect.minY * h)
    }

    private struct Reveal: ViewModifier {
        let move: AnimState, size: CGSize
        func body(content: Content) -> some View {
            if move.kind.rawValue.hasPrefix("Reveal"), move.reveal < 1 {
                let r = move.revealUnitRect
                content.mask(alignment: .topLeading) {
                    Rectangle().frame(width: r.width * size.width, height: r.height * size.height).offset(x: r.minX * size.width, y: r.minY * size.height)
                }
            } else { content }
        }
    }
}

private extension Layer {
    /// Where the button for an own photo sits on screen: in the upper right corner of a sample picture, or in its middle if it is small.
    func badge(origin: CGPoint, scale: Double, canvas: CGSize) -> CGPoint {
        let w = size.width * scale, h = size.height * scale, dx = w < 84 ? 0 : w / 2 - 24, dy = h < 84 ? 0 : 24 - h / 2, c = cos(rotation), s = sin(rotation)
        let x = center.x * scale + dx * c - dy * s, y = center.y * scale + dx * s + dy * c
        return CGPoint(x: origin.x + min(max(x, 22), canvas.width - 22), y: origin.y + min(max(y, 22), canvas.height - 22))
    }
}

/// Selection frame, handles, guides, grid, slide edges and the buttons for own photos.
private struct CanvasMarks: View {
    let model: EditorModel
    let origin: CGPoint, scale: Double, size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if model.showGrid {
                Path { p in
                    for n in 1..<3 {
                        p.move(to: CGPoint(x: size.width * Double(n) / 3, y: 0)); p.addLine(to: CGPoint(x: size.width * Double(n) / 3, y: size.height))
                        p.move(to: CGPoint(x: 0, y: size.height * Double(n) / 3)); p.addLine(to: CGPoint(x: size.width, y: size.height * Double(n) / 3))
                    }
                }
                .stroke(.gray.opacity(0.6), lineWidth: 0.7).offset(x: origin.x, y: origin.y)
            }
            if model.project.pages > 1 {
                Path { p in
                    for n in 1..<model.project.pages {
                        let x = size.width * Double(n) / Double(model.project.pages)
                        p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                    }
                }
                .stroke(Color.accentColor.opacity(0.8), style: StrokeStyle(lineWidth: 1, dash: [6, 5])).offset(x: origin.x, y: origin.y)
            }
            Path { p in
                for g in model.guides {
                    let at = g.at * scale
                    if g.vertical { p.move(to: CGPoint(x: at, y: 0)); p.addLine(to: CGPoint(x: at, y: size.height)) } else { p.move(to: CGPoint(x: 0, y: at)); p.addLine(to: CGPoint(x: size.width, y: at)) }
                }
            }
            .stroke(.pink, lineWidth: 1.2).offset(x: origin.x, y: origin.y)
            ForEach(model.project.layers.filter { $0.isSample && !$0.hidden && !$0.locked }) { l in
                Image(systemName: "photo.badge.plus").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).frame(width: 32, height: 32)
                    .background(.black.opacity(0.5), in: Circle()).overlay { Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1.2) }
                    .position(l.badge(origin: origin, scale: scale, canvas: size))
            }
            if let l = model.selected, !l.hidden {
                let w = l.size.width * scale, h = l.size.height * scale
                ZStack {
                    RoundedRectangle(cornerRadius: 3).stroke(l.locked ? Color.orange : .accentColor, lineWidth: 1.6)
                    if !l.locked {
                        dot("arrow.up.left.and.arrow.down.right", turned: l.flipX != l.flipY).position(x: w, y: h)
                        dot("xmark").position(x: 0, y: 0)
                        if case .shape = l.content {
                            Capsule().fill(.white).frame(width: 7, height: 24).shadow(radius: 1.5).position(x: w, y: h / 2)
                            Capsule().fill(.white).frame(width: 24, height: 7).shadow(radius: 1.5).position(x: w / 2, y: h)
                        }
                    }
                }
                .frame(width: w, height: h)
                .rotationEffect(.radians(l.rotation))
                .position(x: origin.x + l.center.x * scale, y: origin.y + l.center.y * scale)
            }
        }
        .allowsHitTesting(false)
    }

    private func dot(_ symbol: String, turned: Bool = false) -> some View {
        Circle().fill(.white).frame(width: 24, height: 24).shadow(color: .black.opacity(0.35), radius: 2)
            .overlay { Image(systemName: symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(.black) }
    }
}

/// Moves, scales and turns layers with one or two fingers. Without a selection it moves and zooms the canvas.
private struct TouchSurface: UIViewRepresentable {
    let model: EditorModel
    let origin: CGPoint, scale: Double
    let editText: (UUID) -> Void, fill: (UUID) -> Void

    func makeCoordinator() -> Touches { Touches() }
    func makeUIView(context: Context) -> UIView {
        let v = UIView(), t = context.coordinator
        v.backgroundColor = .clear
        let tap = UITapGestureRecognizer(target: t, action: #selector(Touches.tap)), twice = UITapGestureRecognizer(target: t, action: #selector(Touches.twice))
        twice.numberOfTapsRequired = 2
        let pan = UIPanGestureRecognizer(target: t, action: #selector(Touches.pan))
        pan.maximumNumberOfTouches = 2
        for g in [tap, twice, pan, UIPinchGestureRecognizer(target: t, action: #selector(Touches.pinch)), UIRotationGestureRecognizer(target: t, action: #selector(Touches.turn))] {
            g.delegate = t
            v.addGestureRecognizer(g)
        }
        return v
    }
    func updateUIView(_ v: UIView, context: Context) { context.coordinator.view = self }

    final class Touches: NSObject, UIGestureRecognizerDelegate {
        var view: TouchSurface?
        private enum Drag { case none, move(Layer), corner(Layer), wide(Layer), tall(Layer), canvas(CGSize) }
        private var drag = Drag.none
        /// The layer as it was when two fingers came down.
        private var start: Layer?
        private var factor = 1.0, angle = 0.0, zoom = 1.0, snapped = Set<Guide>()

        func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool {
            !(a is UITapGestureRecognizer) && !(b is UITapGestureRecognizer)
        }

        private func canvas(_ p: CGPoint, _ v: TouchSurface) -> CGPoint { CGPoint(x: (p.x - v.origin.x) / v.scale, y: (p.y - v.origin.y) / v.scale) }
        /// A point of the layer's box, in units of it, on screen.
        private func screen(_ l: Layer, _ x: Double, _ y: Double, _ v: TouchSurface) -> CGPoint {
            let dx = (x - 0.5) * l.size.width, dy = (y - 0.5) * l.size.height, c = cos(l.rotation), s = sin(l.rotation)
            return CGPoint(x: v.origin.x + (l.center.x + dx * c - dy * s) * v.scale, y: v.origin.y + (l.center.y + dx * s + dy * c) * v.scale)
        }
        private func near(_ a: CGPoint, _ b: CGPoint, _ d: Double = 24) -> Bool { hypot(a.x - b.x, a.y - b.y) < d }

        /// The top layer with something to touch at a point, or the top one whose box is there.
        private func layer(at p: CGPoint, _ v: TouchSurface) -> UUID? {
            let q = canvas(p, v), all = v.model.project.layers.reversed().filter { !$0.hidden && !$0.locked }
            func inside(_ l: Layer) -> CGPoint? {
                let u = l.unit(q), mx = 10 / max(l.size.width * v.scale, 1), my = 10 / max(l.size.height * v.scale, 1)
                return (-mx...1 + mx).contains(u.x) && (-my...1 + my).contains(u.y) ? u : nil
            }
            for l in all {
                guard let u = inside(l) else { continue }
                guard let b = v.model.baked[l.id] else { return l.id }
                let r = b.content.unitRect
                if b.touch.hit(CGPoint(x: (u.x - r.minX) / r.width, y: (u.y - r.minY) / r.height)) { return l.id }
            }
            return all.first { inside($0) != nil && !$0.isImage }?.id
        }

        @objc func tap(_ g: UITapGestureRecognizer) {
            guard let v = view else { return }
            let p = g.location(in: g.view), m = v.model
            if let l = m.selected, !l.locked, near(p, screen(l, 0, 0, v)) { m.delete(); return }
            let whole = CGSize(width: m.project.width * v.scale, height: m.project.height * v.scale)
            if let l = m.project.layers.last(where: { $0.isSample && !$0.hidden && !$0.locked && near(p, $0.badge(origin: v.origin, scale: v.scale, canvas: whole), 23) }) { v.fill(l.id); return }
            let hit = layer(at: p, v)
            if let hit, let l = m.project.layer(hit) {
                if l.replaceable, l.imageAsset == TemplateLibrary.placeholderID || hit == m.selection && l.isSample { v.fill(hit); return }
                if hit == m.selection, l.isText { v.editText(hit); return }
            }
            m.selection = hit
        }
        @objc func twice(_ g: UITapGestureRecognizer) {
            guard let v = view else { return }
            if let hit = layer(at: g.location(in: g.view), v), v.model.project.layer(hit)?.isText == true { v.model.selection = hit; v.editText(hit) } else if v.model.selection == nil {
                withAnimation(.snappy) { v.model.zoom = 1; v.model.pan = .zero }
            }
        }

        @objc func pan(_ g: UIPanGestureRecognizer) {
            guard let v = view else { return }
            let m = v.model, t = g.translation(in: g.view)
            switch g.state {
            case .began:
                let p = CGPoint(x: g.location(in: g.view).x - t.x, y: g.location(in: g.view).y - t.y)
                m.endStep()
                if g.numberOfTouches > 1 { drag = m.selected.map { $0.locked ? .canvas(m.pan) : .move($0) } ?? .canvas(m.pan); return }
                if let l = m.selected, !l.locked {
                    if near(p, screen(l, 1, 1, v), 30) { drag = .corner(l); return }
                    if case .shape = l.content {
                        if near(p, screen(l, 1, 0.5, v)) { drag = .wide(l); return }
                        if near(p, screen(l, 0.5, 1, v)) { drag = .tall(l); return }
                    }
                    let u = l.unit(canvas(p, v))
                    if (0...1).contains(u.x), (0...1).contains(u.y) { drag = .move(l); return }
                }
                if let hit = layer(at: p, v), let l = m.project.layer(hit) { m.selection = hit; drag = .move(l) } else { drag = .canvas(m.pan) }
            case .changed:
                let by = CGPoint(x: t.x / v.scale, y: t.y / v.scale)
                switch drag {
                case .none: break
                case .canvas(let from): if m.zoom > 1 { m.pan = CGSize(width: from.width + t.x, height: from.height + t.y) }
                case .move(let l):
                    let to = snap(l, CGPoint(x: l.center.x + by.x, y: l.center.y + by.y), v)
                    m.edit(l.id, "move") { $0.center = to }
                case .corner(let l):
                    // The corner stays under the finger: its distance and direction from the middle set size and turn.
                    let c = screen(l, 0.5, 0.5, v), a = screen(l, 1, 1, v), b = CGPoint(x: a.x + t.x, y: a.y + t.y)
                    let k = hypot(b.x - c.x, b.y - c.y) / max(hypot(a.x - c.x, a.y - c.y), 1), w = atan2(b.y - c.y, b.x - c.x) - atan2(a.y - c.y, a.x - c.x)
                    apply(l, k, w, v)
                case .wide(let l), .tall(let l):
                    let c = cos(l.rotation), s = sin(l.rotation), isWide: Bool = if case .wide = drag { true } else { false }
                    let along = isWide ? by.x * c + by.y * s : -by.x * s + by.y * c
                    m.edit(l.id, "stretch") { n in
                        let old = isWide ? l.size.width : l.size.height, new = max(old + along, 12), shift = (new - old) / 2
                        if isWide { n.size.width = new } else { n.size.height = new }
                        n.center = CGPoint(x: l.center.x + (isWide ? shift * c : -shift * s), y: l.center.y + (isWide ? shift * s : shift * c))
                    }
                }
            default:
                drag = .none
                m.guides = []
                snapped = []
                m.endStep()
            }
        }

        @objc func pinch(_ g: UIPinchGestureRecognizer) {
            guard let v = view else { return }
            let m = v.model
            if g.state == .began { begin(m); zoom = m.zoom }
            factor = g.scale
            if let start { apply(start, factor, angle, v, moving: true) } else { m.zoom = min(max(zoom * factor, 1), 6); if m.zoom == 1 { m.pan = .zero } }
            if g.state == .ended || g.state == .cancelled { finish(m); factor = 1 }
        }
        @objc func turn(_ g: UIRotationGestureRecognizer) {
            guard let v = view else { return }
            if g.state == .began { begin(v.model) }
            angle = g.rotation
            if let start { apply(start, factor, angle, v, moving: true) }
            if g.state == .ended || g.state == .cancelled { finish(v.model); angle = 0 }
        }
        private func begin(_ m: EditorModel) {
            guard start == nil else { return }
            m.endStep()
            if let l = m.selected, !l.locked { start = l }
        }
        private func finish(_ m: EditorModel) {
            start = nil
            m.guides = []
            m.endStep()
        }

        private func apply(_ l: Layer, _ k: Double, _ w: Double, _ v: TouchSurface, moving: Bool = false) {
            let most = max(v.model.project.width, v.model.project.height) * 6, long = max(l.size.width, l.size.height)
            let s = min(max(k, 14 / max(long, 1)), most / max(long, 1))
            var r = l.rotation + w
            let near = (r / (.pi / 4)).rounded() * .pi / 4
            if abs(r - near) < 0.05 { r = near }
            v.model.edit(l.id, "move") { n in
                let at = n.center
                n = l
                n.scale(by: s)
                n.rotation = r
                n.center = moving ? at : l.center
            }
        }

        /// Lines the layer up with the canvas and with other layers.
        private func snap(_ l: Layer, _ to: CGPoint, _ v: TouchSurface) -> CGPoint {
            let m = v.model
            guard m.snaps else { return to }
            var moved = l
            moved.center = to
            let b = moved.bounds, reach = 6 / v.scale, p = m.project
            var xs = [0, p.width / 2, p.width], ys = [0, p.height / 2, p.height]
            if p.pages > 1 { for n in 0..<p.pages { let w = p.width / Double(p.pages); xs += [Double(n) * w, (Double(n) + 0.5) * w] } }
            for o in p.layers where o.id != l.id && !o.hidden { let r = o.bounds; xs += [r.minX, r.midX, r.maxX]; ys += [r.minY, r.midY, r.maxY] }
            func best(_ lines: [Double], _ mine: [Double]) -> (by: Double, at: Double)? {
                lines.flatMap { a in mine.map { (by: a - $0, at: a) } }.filter { abs($0.by) < reach }.min { abs($0.by) < abs($1.by) }
            }
            var out = to, found: [Guide] = []
            if let x = best(xs, [b.midX, b.minX, b.maxX]) { out.x += x.by; found.append(Guide(vertical: true, at: x.at)) }
            if let y = best(ys, [b.midY, b.minY, b.maxY]) { out.y += y.by; found.append(Guide(vertical: false, at: y.at)) }
            if !Set(found).subtracting(snapped).isEmpty { Haptics.snap() }
            snapped = Set(found)
            m.guides = found
            return out
        }
    }
}
