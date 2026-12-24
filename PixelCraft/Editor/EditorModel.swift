import CoreGraphics
import Observation
import SwiftUI

/// The panels under the canvas. Which ones show depends on what is selected.
nonisolated enum EditorPanel: String, CaseIterable, Identifiable, Sendable {
    case add, background, resize, layers
    case textStyle, font, color, shape, qr
    case shadow, filter, adjust, outline, corners, border, blur, reflection, opacity, blend, arrange, animate

    var id: Self { self }
    private var facts: (title: String, symbol: String) {
        switch self {
        case .add: ("Add", "plus")
        case .background: ("Background", "square.fill.on.square")
        case .resize: ("Size", "aspectratio")
        case .layers: ("Layers", "square.3.layers.3d")
        case .textStyle: ("Style", "textformat")
        case .font: ("Font", "character")
        case .color: ("Colour", "paintpalette")
        case .shape: ("Shape", "seal")
        case .qr: ("Link", "link")
        case .shadow: ("Shadow", "sun.max")
        case .filter: ("Filter", "camera.filters")
        case .adjust: ("Adjust", "slider.horizontal.3")
        case .outline: ("Outline", "circle.dashed")
        case .corners: ("Corners", "square.dashed")
        case .border: ("Border", "square")
        case .blur: ("Blur", "drop")
        case .reflection: ("Reflection", "rectangle.split.1x2")
        case .opacity: ("Opacity", "circle.lefthalf.filled")
        case .blend: ("Blend", "circle.lefthalf.striped.horizontal")
        case .arrange: ("Arrange", "arrow.up.and.down.and.arrow.left.and.right")
        case .animate: ("Animate", "wand.and.rays")
        }
    }
    var title: String { facts.title }
    var symbol: String { facts.symbol }
    var needsLayer: Bool { ![.add, .background, .resize, .layers].contains(self) }

    static func strip(for layer: Layer?) -> [EditorPanel] {
        guard let layer else { return [.add, .background, .resize, .layers] }
        let look: [EditorPanel] = [.opacity, .blend, .arrange, .animate]
        switch layer.content {
        case .image: return [.shadow, .filter, .adjust, .outline, .corners, .border, .blur, .reflection] + look
        case .text: return [.textStyle, .font, .color, .shadow, .blur, .reflection] + look
        case .shape: return [.shape, .color, .corners, .border, .shadow, .blur, .reflection] + look
        case .sticker: return [.shadow, .outline, .adjust, .blur, .reflection] + look
        case .symbol: return [.color, .shadow, .outline, .blur, .reflection] + look
        case .qr: return [.qr, .color, .shadow] + look
        }
    }
}

/// A line the moving layer has just lined up with, in canvas pixels.
nonisolated struct Guide: Hashable, Sendable { var vertical: Bool; var at: Double }

/// Where a baked layer has something to touch.
nonisolated struct TouchMap: Sendable {
    private static let side = 48
    private var alpha: [UInt8]
    init(_ image: CGImage) {
        var px = [UInt8](repeating: 0, count: Self.side * Self.side)
        px.withUnsafeMutableBytes { p in
            let ctx = CGContext(data: p.baseAddress, width: Self.side, height: Self.side, bitsPerComponent: 8, bytesPerRow: Self.side,
                                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
            ctx?.draw(image, in: CGRect(x: 0, y: 0, width: Self.side, height: Self.side))
        }
        alpha = px
    }
    /// `p` in units of the image, from its top left corner.
    func hit(_ p: CGPoint) -> Bool {
        let x = Int(p.x * Double(Self.side)), y = Int(p.y * Double(Self.side))
        for dy in -1...1 { for dx in -1...1 where (0..<Self.side).contains(x + dx) && (0..<Self.side).contains(y + dy) && alpha[(y + dy) * Self.side + x + dx] > 24 { return true } }
        return false
    }
}

/// One open design: the document, undo, the selection, and the pictures drawn for each layer.
@Observable final class EditorModel {
    struct Baked {
        var content: Placed, contentKey: Int, touch: TouchMap
        var shadow: Placed?, shadowKey = 0
        var reflection: Placed?, reflectionKey = 0
    }

    private(set) var project: Project
    var selection: UUID? {
        didSet {
            guard selection != oldValue else { return }
            endStep()
            if let p = panel, p.needsLayer, !EditorPanel.strip(for: selected).contains(p) { panel = nil }
        }
    }
    var panel: EditorPanel?
    private(set) var baked: [UUID: Baked] = [:]
    /// Layers whose 3D shadow is being drawn right now.
    private(set) var casting: Set<UUID> = []
    var busy: String?
    var error: String?
    /// An image that was just placed in a template and still has its background.
    var offerCutout: UUID?
    var guides: [Guide] = []
    var zoom = 1.0
    var pan = CGSize.zero
    var showGrid = false
    var snaps = true
    /// When the animation preview started, while it plays.
    private(set) var playing: Date?

    private(set) var undos: [Project] = []
    private(set) var redos: [Project] = []
    @ObservationIgnored private var step: (key: String, at: Date)?
    @ObservationIgnored private var started = false
    @ObservationIgnored private var working: Set<UUID> = []
    /// A shadow control is being dragged, so shadows are drawn quickly.
    @ObservationIgnored private var quick = false
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var changed = false

    init(_ session: EditorSession) {
        project = session.project
        selection = session.selectLayer
        panel = session.initialPanel
    }

    /// Begins drawing. Not in `init`: SwiftUI makes an editor every time it looks at the screen that shows one, and keeps only the first.
    func start() {
        guard !started else { return }
        started = true
        refresh()
        if project.layers.contains(where: { $0.isImage }) { Task.detached(priority: .utility) { await ShadowEngine.shared.warmUp() } }
    }

    var selected: Layer? { project.layer(selection) }

    // MARK: Changes

    /// Every change goes through here. Changes that share a `key` and follow each other become one undo step.
    func change(_ key: String? = nil, _ edit: (inout Project) -> Void) {
        var new = project
        edit(&new)
        guard new != project else { return }
        let now = Date(), same = key != nil && step?.key == key && now.timeIntervalSince(step!.at) < 1.5
        if !same {
            undos.append(project)
            if undos.count > 80 { undos.removeFirst() }
        }
        redos = []
        step = key.map { ($0, now) }
        project = new
        changed = true
        refresh()
        scheduleSave()
    }

    /// Changes the selected layer.
    func edit(_ key: String? = nil, _ f: (inout Layer) -> Void) {
        guard let id = selection else { return }
        edit(id, key, f)
    }
    func edit(_ id: UUID, _ key: String? = nil, _ f: (inout Layer) -> Void) {
        change(key.map { $0 + id.uuidString }) { p in if let i = p.index(of: id) { f(&p.layers[i]) } }
    }
    func editText(_ key: String? = nil, _ f: (inout TextSpec) -> Void) {
        edit(key) { l in
            guard var t = l.text else { return }
            f(&t)
            l.text = t
            l.remeasure()
        }
    }

    /// The next change starts a new undo step.
    func endStep() { step = nil }

    func undo() { swap(&undos, &redos) }
    func redo() { swap(&redos, &undos) }
    private func swap(_ from: inout [Project], _ to: inout [Project]) {
        guard let p = from.popLast() else { return }
        to.append(project)
        step = nil
        project = p
        if project.layer(selection) == nil { selection = nil }
        changed = true
        refresh()
        scheduleSave()
    }

    // MARK: Pictures of the layers

    /// Output pixels per canvas pixel in the editor. Exports are drawn separately at full size.
    private var bakeScale: Double { min(1, 1400 / max(project.width, project.height)) }

    private func keys(_ l: Layer) -> (content: Int, shadow: Int, reflection: Int) {
        let c = l.appearanceKey
        var s = Hasher(), r = Hasher()
        s.combine(c); s.combine(l.shadow); s.combine(quick && l.shadow.mode == .soft3D)
        r.combine(c); r.combine(l.reflection)
        return (c, l.shadow.mode == .none ? 0 : s.finalize(), l.reflection.enabled ? r.finalize() : 0)
    }
    private func isFresh(_ l: Layer) -> Bool {
        guard let b = baked[l.id] else { return false }
        let k = keys(l)
        return b.contentKey == k.content && b.shadowKey == k.shadow && b.reflectionKey == k.reflection
    }

    /// Redraws the layers that changed, one drawing per layer at a time, always the newest state.
    func refresh() {
        let ids = Set(project.layers.map(\.id))
        for id in baked.keys where !ids.contains(id) { baked[id] = nil }
        for l in project.layers where !l.hidden && !working.contains(l.id) && !isFresh(l) {
            working.insert(l.id)
            Task { await bake(l.id) }
        }
    }

    private func bake(_ id: UUID) async {
        defer { working.remove(id) }
        while let l = project.layer(id), !l.hidden, !isFresh(l) {
            let k = keys(l), scale = bakeScale, quick = quick
            var b: Baked
            if let old = baked[id], old.contentKey == k.content { b = old } else {
                guard let made = await backgroundValue({ LayerBaker.content(l, scale: scale).map { ($0, TouchMap($0.image)) } }) else { return }
                b = baked[id] ?? Baked(content: made.0, contentKey: k.content, touch: made.1)
                b.content = made.0; b.contentKey = k.content; b.touch = made.1
                baked[id] = b
            }
            let content = b.content
            if b.reflectionKey != k.reflection {
                b.reflection = l.reflection.enabled ? await backgroundValue { LayerBaker.reflection(content, layer: l) } : nil
                b.reflectionKey = k.reflection
            }
            if b.shadowKey != k.shadow {
                switch l.shadow.mode {
                case .none: b.shadow = nil
                case .drop: b.shadow = await backgroundValue { LayerBaker.dropShadow(content, layer: l) }
                case .soft3D:
                    casting.insert(id)
                    b.shadow = await LayerBaker.softShadow(content, layer: l, key: "edit-\(id)-\(k.content)", preview: quick)
                    casting.remove(id)
                    if b.shadow == nil { error = "The 3D shadow could not be drawn for this picture." }
                }
                b.shadowKey = k.shadow
            }
            if project.layer(id) != nil { baked[id] = b }
        }
    }

    /// Shadows are drawn quickly while a control moves and properly when it's let go.
    func adjustShadow(ended: Bool, _ f: (inout ShadowStyle) -> Void) {
        quick = !ended
        edit("shadow") { f(&$0.shadow) }
        if ended { endStep(); refresh() }
    }

    /// Everything as pictures at the editor's size, for thumbnails.
    private func picture(maxSide: Double) -> CGImage? {
        let r = baked.mapValues { LayerRender(content: $0.content, shadow: $0.shadow, reflection: $0.reflection) }
        return CanvasRenderer.compose(project, renders: r, scale: CanvasRenderer.scale(project, maxSide: maxSide), time: nil)
    }

    // MARK: Saving

    private func scheduleSave() {
        saving?.cancel()
        saving = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled, let self else { return }
            self.save()
        }
    }
    func save() {
        guard changed || !project.layers.isEmpty else { return }
        ProjectStore.shared.save(project, thumbnail: picture(maxSide: 600))
        changed = false
    }
    func close() {
        saving?.cancel()
        playing = nil
        save()
    }
    func rename(_ name: String) {
        let n = name.trimmingCharacters(in: .whitespaces)
        if !n.isEmpty { change { $0.name = n } }
    }

    // MARK: Animation preview

    func play() {
        selection = nil
        panel = nil
        let began = Date()
        playing = began
        Task {
            try? await Task.sleep(for: .seconds(project.animationLength))
            if playing == began { playing = nil }
        }
    }
    func stop() { playing = nil }

    // MARK: Adding

    private func add(_ l: Layer, open: EditorPanel? = nil) {
        change { $0.layers.append(l) }
        selection = l.id
        panel = open
        Haptics.tap()
    }
    private var middle: CGPoint { CGPoint(x: project.width / 2, y: project.height / 2) }
    private var short: Double { min(project.width, project.height) }

    func addImage(_ image: CGImage, name: String? = nil) async {
        guard let made = await backgroundValue({ () -> (String, String)? in
            guard let id = try? AssetStore.save(image) else { return nil }
            return (id, name ?? OnDeviceAI.label(for: ImageKit.flattened(ImageKit.downscaled(image, maxSide: 600), on: CGColor(gray: 1, alpha: 1))) ?? "Photo")
        }) else { error = "This picture could not be saved on the device."; return }
        add(.image(made.0, imageSize: ImageKit.size(image), in: project.size, fraction: 0.6, name: made.1))
    }
    func addText(_ t: TextSpec? = nil) {
        var s = t ?? TextSpec()
        if t == nil { s.fontSize = short * 0.1; if case .color(let c) = project.background, c.luminance < 0.4 { s.color = .white } }
        add(.text(s, center: middle), open: t == nil ? .textStyle : nil)
    }
    func addShape(_ kind: ShapeSpec.Kind) {
        var s = ShapeSpec.plain(kind)
        s.fill = .color(RGBA(r: 0.98, g: 0.78, b: 0.3))
        add(.shape(s, center: middle, size: CGSize(width: short * 0.5, height: short * 0.5)), open: .shape)
    }
    func addSticker(_ emoji: String) { add(Layer(name: "Sticker", content: .sticker(emoji), center: middle, size: CGSize(width: short * 0.3, height: short * 0.3))) }
    func addSymbol(_ name: String) { add(Layer(name: "Icon", content: .symbol(name, .black), center: middle, size: CGSize(width: short * 0.3, height: short * 0.3)), open: .color) }
    func addQR(_ text: String) { add(Layer(name: "QR Code", content: .qr(text, .black), center: middle, size: CGSize(width: short * 0.4, height: short * 0.4)), open: .qr) }

    // MARK: Pictures in layers

    /// The place of a template's cut-out thing, kept so that the user's own thing fills it too.
    private struct Place { var center: CGPoint, size: CGSize, shown: CGSize, stands: Bool }
    private var places: [UUID: Place] = [:]

    /// Puts another picture in an image layer. It keeps the layer's place and stays inside its box.
    func replace(_ id: UUID, with image: CGImage) async {
        guard let asset = await backgroundValue({ try? AssetStore.save(image) }) else { error = "This picture could not be saved on the device."; return }
        let old = project.layer(id), wasSlot = old?.replaceable == true && old?.fit == .fit
        edit(id) { l in
            l.content = .image(asset)
            l.crop = nil
            if l.fit == .fit {
                let s = min(l.size.width / Double(image.width), l.size.height / Double(image.height))
                l.size = CGSize(width: Double(image.width) * s, height: Double(image.height) * s)
            }
        }
        selection = id
        if wasSlot, let old, let now = project.layer(id) { places[id] = Place(center: old.center, size: old.size, shown: now.size, stands: old.isSample) }
        // Frames are meant for whole photos.
        if wasSlot, !ImageKit.isCutout(image) { offerCutout = id }
    }

    /// The picture of an image layer as it is stored, cropped like the layer.
    func source(_ id: UUID?) async -> CGImage? {
        guard let l = project.layer(id), let asset = l.imageAsset else { return nil }
        return await backgroundValue { AssetStore.load(asset).map { LayerBaker.cropped($0, l.crop) } }
    }

    /// Lifts the subject of the layer's picture and shrinks the layer to it. In a frame the subject stays where it is.
    func cutOut(_ id: UUID) async {
        guard let image = await source(id), let layer = project.layer(id) else { return }
        let framed = layer.fit == .fill, place = places[id].flatMap { $0.center == layer.center && $0.shown == layer.size ? $0 : nil }
        busy = "Cutting out"
        defer { busy = nil }
        do {
            let (cut, box, ends) = try await inBackground { () -> (CGImage, CGRect, Edge.Set) in
                let c = try OnDeviceAI.removeBackground(image)
                guard let r = ImageKit.opaqueBounds(c), let t = c.cropping(to: r) else { throw AppError("Nothing in this picture stands out enough to cut out.") }
                if framed { return (c, CGRect(x: 0, y: 0, width: 1, height: 1), []) }
                return (t, CGRect(x: r.minX / Double(c.width), y: r.minY / Double(c.height), width: r.width / Double(c.width), height: r.height / Double(c.height)), ProductBuilder.cutSides(c, r))
            }
            // What the photo cut off below, like a portrait, stands on nothing that could catch its shadow.
            try use(cut, in: id, box: box) { l in
                if ends.contains(.bottom), l.shadow.mode == .soft3D { l.shadow.mode = .none }
                guard let place else { return }
                let s = min(place.size.width / l.size.width, place.size.height / l.size.height)
                l.size = CGSize(width: l.size.width * s, height: l.size.height * s)
                // Things stand on the lower edge of their place.
                let down = place.stands ? (place.size.height - l.size.height) / 2 : 0
                l.center = CGPoint(x: place.center.x - down * sin(l.rotation), y: place.center.y + down * cos(l.rotation))
            }
            Haptics.success()
        } catch { self.error = error.localizedDescription }
    }

    /// Swaps a layer's picture for an edited one. `box` is the part of the old picture it covers, in units of it, and `also` changes the layer in the same step.
    func use(_ image: CGImage, in id: UUID, box: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1), also: (inout Layer) -> Void = { _ in }) throws {
        let asset = try AssetStore.save(image)
        edit(id) { l in
            let old = l.size, dx = (box.midX - 0.5) * old.width * (l.flipX ? -1 : 1), dy = (box.midY - 0.5) * old.height * (l.flipY ? -1 : 1)
            l.center.x += dx * cos(l.rotation) - dy * sin(l.rotation)
            l.center.y += dx * sin(l.rotation) + dy * cos(l.rotation)
            l.size = CGSize(width: old.width * box.width, height: old.height * box.height)
            if box.width == 1, box.height == 1, l.fit == .fit {
                // A tool can change the shape of a picture. The longer side keeps its length.
                let s = max(old.width, old.height) / Double(max(image.width, image.height))
                l.size = CGSize(width: Double(image.width) * s, height: Double(image.height) * s)
            }
            l.content = .image(asset)
            l.crop = nil
            also(&l)
        }
    }

    func setCrop(_ id: UUID, _ r: CGRect) {
        edit(id) { l in
            let old = l.crop ?? CGRect(x: 0, y: 0, width: 1, height: 1)
            l.size = CGSize(width: l.size.width / old.width * r.width, height: l.size.height / old.height * r.height)
            l.crop = r == CGRect(x: 0, y: 0, width: 1, height: 1) ? nil : r
        }
    }

    // MARK: Arranging

    func duplicate() {
        guard var l = selected else { return }
        l.id = UUID()
        l.center.x += short * 0.05
        l.center.y += short * 0.05
        l.replaceable = false
        change { p in p.layers.insert(l, at: (p.index(of: selection) ?? p.layers.count - 1) + 1) }
        selection = l.id
    }
    func delete(_ id: UUID? = nil) {
        guard let id = id ?? selection else { return }
        change { $0.layers.removeAll { $0.id == id } }
        if selection == id { selection = nil }
    }
    enum Order { case front, forward, backward, back }
    func order(_ o: Order) {
        change { p in
            guard let i = p.index(of: selection) else { return }
            let l = p.layers.remove(at: i), end = p.layers.count
            let to = switch o { case .front: end; case .forward: min(i + 1, end); case .backward: max(i - 1, 0); case .back: 0 }
            p.layers.insert(l, at: to)
        }
    }
    enum Side: String, CaseIterable { case left, middle, right, top, centre, bottom }
    func align(_ s: Side) {
        edit { l in
            let b = l.bounds
            switch s {
            case .left: l.center.x -= b.minX
            case .middle: l.center.x = project.width / 2
            case .right: l.center.x += project.width - b.maxX
            case .top: l.center.y -= b.minY
            case .centre: l.center.y = project.height / 2
            case .bottom: l.center.y += project.height - b.maxY
            }
        }
    }
    func nudge(_ x: Double, _ y: Double) { edit("nudge") { $0.center.x += x * short / 400; $0.center.y += y * short / 400 } }

    /// Changes the canvas. The design is scaled to fit and stays in the middle, or keeps its size.
    func resize(to size: CGSize, scaling: Bool) {
        change { p in
            let old = p.size, s = scaling ? min(size.width / old.width, size.height / old.height) : 1
            p.width = size.width
            p.height = size.height
            if p.pages > 1 { p.pages = 1 }
            for i in p.layers.indices {
                p.layers[i].center = CGPoint(x: size.width / 2 + (p.layers[i].center.x - old.width / 2) * s, y: size.height / 2 + (p.layers[i].center.y - old.height / 2) * s)
                p.layers[i].scale(by: s)
            }
        }
        zoom = 1
        pan = .zero
    }
}

nonisolated extension RGBA {
    var luminance: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b }
}

nonisolated extension Layer {
    /// The upright box around the layer as it is turned.
    var bounds: CGRect {
        let c = abs(cos(rotation)), s = abs(sin(rotation)), w = size.width * c + size.height * s, h = size.width * s + size.height * c
        return CGRect(x: center.x - w / 2, y: center.y - h / 2, width: w, height: h)
    }
    /// Makes the layer larger or smaller around its centre.
    mutating func scale(by s: Double) {
        guard s != 1 else { return }
        if var t = text {
            t.fontSize = min(max(t.fontSize * s, 4), 4000)
            text = t
            remeasure()
        } else { size = CGSize(width: size.width * s, height: size.height * s) }
    }
    /// A canvas point in units of the layer's box, from its top left corner.
    func unit(_ p: CGPoint) -> CGPoint {
        let dx = p.x - center.x, dy = p.y - center.y, c = cos(-rotation), s = sin(-rotation)
        let x = (dx * c - dy * s) * (flipX ? -1 : 1), y = (dx * s + dy * c) * (flipY ? -1 : 1)
        return CGPoint(x: x / max(size.width, 1) + 0.5, y: y / max(size.height, 1) + 0.5)
    }
}
