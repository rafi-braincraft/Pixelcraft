import SwiftUI

/// The usual shape of a photo tool: the picture on top and its controls below. Before there is a picture it asks for one.
struct PhotoTool<Stage: View, Controls: View>: View {
    let tool: ToolID
    let busy: String?
    @Binding var error: String?
    @Binding var image: CGImage?
    var hint: String
    var maxPixelSize = 2400
    var changed: (CGImage) -> Void = { _ in }
    let stage: Stage, controls: Controls
    @Environment(\.handoff) private var handoff

    init(tool: ToolID, busy: String?, error: Binding<String?>, image: Binding<CGImage?>, hint: String, maxPixelSize: Int = 2400, changed: @escaping (CGImage) -> Void = { _ in },
         @ViewBuilder _ stage: () -> Stage, @ViewBuilder controls: () -> Controls) {
        self.tool = tool; self.busy = busy; _error = error; _image = image
        self.hint = hint; self.maxPixelSize = maxPixelSize; self.changed = changed
        self.stage = stage(); self.controls = controls()
    }

    var body: some View {
        ToolScreen(tool: tool, busy: busy, error: $error) {
            if image == nil {
                VStack { PhotoDropZone(subtitle: hint, symbol: tool.symbol, maxPixelSize: maxPixelSize) { set($0) }; Spacer() }.padding()
            } else {
                VStack(spacing: 14) {
                    stage.frame(maxWidth: .infinity, maxHeight: .infinity)
                    controls
                }.padding(.horizontal).padding(.bottom, 10)
            }
        } trailing: {
            if image != nil, handoff == nil { PhotoPickButton(maxPixelSize: maxPixelSize, onPick: set) { Text("New photo") } }
        }
        .onAppear { if image == nil, let h = handoff { set(h.image) } }
    }
    private func set(_ i: CGImage) { image = i; changed(i) }
}

// MARK: - Cut out

struct CutoutScreen: View {
    @State private var image: CGImage?
    @State private var found: SubjectSegmentation?
    @State private var chosen = IndexSet()
    @State private var base: CGImage?
    @State private var strokes: [Stroke2D] = []
    @State private var result: CGImage?
    @State private var mode = 0
    @State private var brush = 0.08
    @State private var backdrop = Fill.transparent
    @State private var busy: String?
    @State private var error: String?

    var body: some View {
        PhotoTool(tool: .removeBackground, busy: busy, error: $error, image: $image, hint: "People, products, pets, anything that stands out", changed: { load($0) }) {
            if let image {
                PaintView(size: ImageKit.size(image), strokes: $strokes, brush: mode == 3 ? 0.012 : brush, erase: mode == 2, color: mode == 3 ? .accentColor : .clear, tapped: mode == 0 ? { tap($0) } : nil, finished: { if mode == 3 { circle() } else { rebuild() } }) {
                    ZStack {
                        FillView(fill: backdrop)
                        if mode != 0 { Image(decorative: image, scale: 1).resizable().opacity(0.25) }
                        if let result { Image(decorative: result, scale: 1).resizable() }
                    }
                }
            }
        } controls: {
            Picker("Mode", selection: $mode) { Text("Tap").tag(0); Text("Circle").tag(3); Text("Bring back").tag(1); Text("Rub out").tag(2) }.pickerStyle(.segmented)
            if mode == 3 {
                Text("Draw around something to keep it, or to leave it out again.").font(.footnote).foregroundStyle(.secondary)
            } else if mode == 0 {
                Text(found.map { $0.allInstances.count > 1 ? "Tap a subject to leave it out or bring it back." : "Tap the subject to leave it out or bring it back." } ?? "Use the brushes to choose what stays.").font(.footnote).foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        look(.transparent); look(.color(.white)); look(.color(.black))
                        ForEach(RGBA.palette.dropFirst(4).prefix(8), id: \.self) { look(.color($0)) }
                        ForEach(GradientFill.presets.prefix(4), id: \.self) { look(.gradient($0)) }
                    }.padding(3)
                }
            } else {
                HStack { BrushRow(size: $brush); Button { if !strokes.isEmpty { strokes.removeLast(); rebuild() } } label: { Image(systemName: "arrow.uturn.backward") }.disabled(strokes.isEmpty).accessibilityLabel("Undo stroke") }
            }
            if AppSettings.shared.hasCloudKey { Button { finer() } label: { Label("Finer edges with cloud AI", systemImage: "sparkles") }.font(.subheadline) }
            if let done = flattened { ResultActions(image: done, tool: .removeBackground) }
        }
    }

    private var flattened: CGImage? {
        guard let result else { return nil }
        if backdrop == .transparent { return result }
        guard let c = ImageKit.context(width: result.width, height: result.height) else { return result }
        let box = CGRect(x: 0, y: 0, width: result.width, height: result.height)
        c.translateBy(x: 0, y: box.height); c.scaleBy(x: 1, y: -1)
        CanvasRenderer.drawBackground(backdrop, in: box, c)
        CanvasRenderer.draw(result, in: box, c)
        return c.makeImage()
    }

    private func look(_ f: Fill) -> some View {
        Button { backdrop = f } label: { FillView(fill: f).frame(width: 40, height: 40).clipShape(Circle()).overlay { Circle().stroke(backdrop == f ? Color.accentColor : .gray.opacity(0.3), lineWidth: backdrop == f ? 2.5 : 0.8).padding(backdrop == f ? -3 : 0) } }.buttonStyle(.plain)
    }

    private func load(_ i: CGImage) {
        strokes = []; result = nil; found = nil; base = nil
        busy = "Finding the subject"
        Task {
            defer { busy = nil }
            if ImageKit.isCutout(i) { base = await backgroundValue { ImageKit.alphaMask(of: i) }; result = i; return }
            do {
                let s = try await inBackground { try SubjectSegmentation(i) }
                found = s; chosen = s.allInstances
                try await choose()
            } catch {
                // Nothing found: everything starts removed and the brush brings back what should stay.
                base = Painting.mask([], width: i.width, height: i.height)
                mode = 1
                rebuild()
                self.error = "Nothing stood out by itself. Paint over what you want to keep."
            }
        }
    }
    private func choose() async throws {
        guard let found, let image else { return }
        let c = chosen
        base = c.isEmpty ? Painting.mask([], width: image.width, height: image.height) : try await inBackground { try found.mask(c) }
        rebuild()
    }
    private func tap(_ p: CGPoint) {
        guard let found, let n = found.instance(at: p) else { return }
        if chosen.contains(n) { chosen.remove(n) } else { chosen.insert(n) }
        Haptics.tap()
        Task { do { try await choose() } catch { self.error = error.localizedDescription } }
    }
    private func rebuild() {
        guard let image, let base else { return }
        let s = strokes
        // With nothing left there is no result to save or share.
        Task { result = await backgroundValue { Painting.mask(s, width: image.width, height: image.height, over: base, soft: s.isEmpty ? 0 : 0.8).flatMap { EdgeFinish.cut(image, $0) }.flatMap { ImageKit.opaqueBounds($0) == nil ? nil : $0 } } }
    }
    private func circle() {
        guard let image, let ring = strokes.popLast() else { return }
        busy = "Finding what you circled"
        Task {
            defer { busy = nil }
            do {
                let old = base
                base = try await inBackground { Lasso.toggle(try Lasso.mask(ring.points, in: image), in: old, size: ImageKit.size(image)) }
                Haptics.tap(); rebuild()
            } catch { self.error = error.localizedDescription }
        }
    }
    private func finer() {
        guard let image else { return }
        busy = "Working on the edges"
        Task {
            defer { busy = nil }
            do {
                let c = try await CloudAI.current().removeBackgroundHD(image)
                strokes = []
                base = await backgroundValue { ImageKit.alphaMask(of: c) }
                rebuild()
            } catch { self.error = error.localizedDescription }
        }
    }
}

// MARK: - Tools that open the editor

/// Prepares a photo and opens the editor on the right panel, so everything stays changeable.
struct QuickStart: View {
    let tool: ToolID
    @Environment(AppModel.self) private var app
    @State private var image: CGImage?
    @State private var busy: String?
    @State private var error: String?

    var body: some View {
        PhotoTool(tool: tool, busy: busy, error: $error, image: $image, hint: tool.subtitle, maxPixelSize: 4096, changed: { go($0) }) { if let image { ImagePreview(image: image) } } controls: {
            if busy == nil { Button("Try again") { if let image { go(image) } }.buttonStyle(.borderedProminent).controlSize(.large) }
        }
    }

    private func go(_ i: CGImage) {
        busy = tool == .filter ? "Opening" : "Cutting out"
        Task {
            defer { busy = nil }
            do {
                switch tool {
                case .filter: app.openEditor(AppModel.project(with: i, name: tool.title, panel: .filter))
                case .outline:
                    let cut = try await inBackground { try ProductBuilder.subject(i) }, side = Double(max(cut.image.width, cut.image.height)) * 1.2
                    var p = try ProductBuilder.project(cut, name: tool.title, canvas: CGSize(width: side, height: side), background: .transparent, margin: 0.1, pin: false)
                    let look = OutlineLook.all[0]
                    p.layers[0].outline = OutlineStyle(enabled: true, color: look.color, width: look.width, smoothness: look.smooth)
                    p.layers[0].shadow.mode = .drop
                    app.openEditor(EditorSession(project: p, initialPanel: .outline, selectLayer: p.layers[0].id))
                default:
                    let cut = try await inBackground { try ProductBuilder.subject(i) }
                    let p = try ProductBuilder.project(cut, name: tool.title, canvas: CGSize(width: 1600, height: 1600), background: .color(.white), margin: 0.2, shadow: ProductBuilder.floorShadow, pin: false)
                    app.openEditor(EditorSession(project: p, initialPanel: .shadow, selectLayer: p.layers[0].id))
                }
            } catch { self.error = error.localizedDescription }
        }
    }
}
struct ShadowScreen: View { var body: some View { QuickStart(tool: .aiShadows) } }
struct FilterScreen: View { var body: some View { QuickStart(tool: .filter) } }
struct OutlineScreen: View { var body: some View { QuickStart(tool: .outline) } }

// MARK: - New background

struct BackgroundScreen: View {
    @Environment(AppModel.self) private var app
    @State private var image: CGImage?
    @State private var product: ProductBuilder.Subject?
    @State private var project: Project?
    @State private var preview: CGImage?
    @State private var tab = 0
    @State private var set: String?
    @State private var scene = ""
    @State private var size = CanvasPreset.all[0]
    @State private var busy: String?
    @State private var error: String?
    @State private var drawing: Task<Void, Never>?
    private static let ideas = ["On a marble kitchen counter in soft morning light", "On a rock by a mountain lake at sunrise", "On a wooden desk next to a window with plants", "On wet sand at the beach at golden hour", "On moss in a quiet forest", "In a cosy living room in winter", "By a turquoise swimming pool in summer", "On a city rooftop at night with bokeh lights"]

    var body: some View {
        PhotoTool(tool: .aiBackgrounds, busy: busy, error: $error, image: $image, hint: "Your product stays exactly as it is", changed: { load($0) }) {
            if let preview { ImagePreview(image: preview) } else if let image { ImagePreview(image: image) }
        } controls: {
            HStack {
                Picker("Kind", selection: $tab) { Text("Studio").tag(0); Text("Describe").tag(1) }.pickerStyle(.segmented)
                Menu { ForEach(CanvasPreset.all.prefix(5)) { p in Button(p.name) { size = p; rebuild(project?.background ?? .color(.white)) } } } label: { Label(size.name, systemImage: size.symbol).font(.subheadline).lineLimit(1) }
            }
            if tab == 0 {
                ScrollView { LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) { ForEach(StudioSet.all) { s in StudioTile(set: s, on: set == s.id) { use(s) } } }.padding(3) }.frame(height: 210)
            } else {
                VStack(spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { ForEach(Self.ideas, id: \.self) { i in Button(i) { scene = i }.font(.footnote).lineLimit(1).padding(.horizontal, 12).frame(height: 34).background(Color(.secondarySystemBackground), in: Capsule()).buttonStyle(.plain) } } }
                    PromptBar(text: $scene, placeholder: "Where is it?", disabled: product == nil) { describe() }
                    Text(AppSettings.shared.hasCloudKey ? "Made by a cloud model. Your product is sent along so light and scale fit." : "Drawn on this device by Image Playground, as an illustration. Add a fal.ai key in Settings for photo scenes.").font(.caption).foregroundStyle(.secondary)
                }
            }
            if let project, preview != nil {
                HStack(spacing: 10) {
                    Button { save() } label: { Label("Save", systemImage: "arrow.down.to.line").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                    Button { app.openEditor(EditorSession(project: project, selectLayer: project.layers.first?.id)) } label: { Label("Edit", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                }.controlSize(.large)
            }
        }
    }

    private func load(_ i: CGImage) {
        product = nil; project = nil; preview = nil
        busy = "Cutting out"
        Task {
            defer { busy = nil }
            do { product = try await inBackground { try ProductBuilder.subject(i) }; use(StudioSet.all[0]) } catch { self.error = error.localizedDescription; image = nil }
        }
    }
    private func use(_ s: StudioSet) {
        set = s.id
        let canvas = CGSize(width: size.width, height: size.height)
        Task { if let id = await backgroundValue({ s.draw(size: canvas, maxSide: 2400).flatMap { try? AssetStore.save($0) } }) { rebuild(.image(id)) } }
    }
    private func rebuild(_ f: Fill) {
        guard let product else { return }
        drawing?.cancel()
        drawing = Task {
            do {
                let canvas = CGSize(width: size.width, height: size.height)
                let p = try await inBackground { try ProductBuilder.project(product, name: "Product", canvas: canvas, background: f, margin: 0.16, shadow: ProductBuilder.floorShadow) }
                guard !Task.isCancelled else { return }
                project = p
                let made = await CanvasRenderer.thumbnail(p, maxSide: 1200)
                if !Task.isCancelled { preview = made }
            } catch { self.error = error.localizedDescription }
        }
    }
    private func describe() {
        guard let product else { return }
        busy = "Building the scene"
        let words = scene, canvas = CGSize(width: size.width, height: size.height)
        Task {
            defer { busy = nil }
            do {
                let made: CGImage
                if AppSettings.shared.hasCloudKey {
                    // The model paints everything but the product, which keeps its own pixels.
                    let p = try await inBackground { try ProductBuilder.project(product, name: "Product", canvas: canvas, background: .transparent, margin: 0.2) }
                    guard var placed = await CanvasRenderer.render(p, scale: min(1, 1440 / max(canvas.width, canvas.height))) else { throw AppError("The product could not be placed.") }
                    guard let mask = ImageKit.alphaMask(of: placed, inverted: true, dilate: -1) else { throw AppError("The product could not be placed.") }
                    placed = ImageKit.flattened(placed, on: CGColor(gray: 0.92, alpha: 1))
                    made = try await CloudAI.current().fill(placed, mask: mask, prompt: words + ". Professional product photograph, realistic light and contact shadow under the product, sharp.")
                    let id = try AssetStore.save(made)
                    var q = p
                    q.background = .image(id)
                    project = q
                    preview = await CanvasRenderer.thumbnail(q, maxSide: 1200)
                } else {
                    made = try await PlaygroundImages.generate(words + ", empty scene with free space in the middle")[0]
                    rebuild(.image(try AssetStore.save(made)))
                }
                set = nil
            } catch { self.error = error.localizedDescription }
        }
    }
    private func save() {
        guard let project else { return }
        busy = "Saving"
        Task {
            defer { busy = nil }
            do {
                guard let full = await CanvasRenderer.render(project, scale: 1) else { throw AppError("The picture could not be drawn.") }
                try await MediaIO.saveImage(full, png: false)
                await MediaStore.shared.keep(full, tool: ToolID.aiBackgrounds.title)
                Haptics.success()
            } catch { self.error = error.localizedDescription }
        }
    }
}

// MARK: - Erase and extend

struct RetouchScreen: View {
    @State private var image: CGImage?
    @State private var past: [CGImage] = []
    @State private var strokes: [Stroke2D] = []
    @State private var brush = 0.07
    @State private var cloud = false
    @State private var words = ""
    @State private var busy: String?
    @State private var error: String?

    var body: some View {
        PhotoTool(tool: .retouch, busy: busy, error: $error, image: $image, hint: "Paint over a stain, a wire, a passer-by", changed: { _ in past = []; strokes = [] }) {
            if let image { PaintView(size: ImageKit.size(image), strokes: $strokes, brush: brush) { Image(decorative: image, scale: 1).resizable() } }
        } controls: {
            HStack(spacing: 14) {
                BrushRow(size: $brush)
                Button { if strokes.isEmpty { if let p = past.popLast() { image = p } } else { strokes.removeLast() } } label: { Image(systemName: "arrow.uturn.backward") }.disabled(strokes.isEmpty && past.isEmpty).accessibilityLabel("Undo")
            }
            if AppSettings.shared.hasCloudKey {
                Toggle("Use cloud AI", isOn: $cloud).font(.subheadline)
                if cloud { TextField("Put something there instead (optional)", text: $words).textFieldStyle(.roundedBorder) }
            }
            Button { run() } label: { Label(strokes.isEmpty ? "Paint over what should go" : words.isEmpty || !cloud ? "Erase" : "Replace", systemImage: "eraser").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).controlSize(.large).disabled(strokes.isEmpty)
            if !past.isEmpty, strokes.isEmpty, let image { ResultActions(image: image, tool: .retouch) }
        }
    }

    private func run() {
        guard let image else { return }
        let s = strokes, useCloud = cloud && AppSettings.shared.hasCloudKey, prompt = words
        busy = "Filling in"
        Task {
            defer { busy = nil }
            do {
                guard let mask = Painting.mask(s, width: image.width, height: image.height, soft: useCloud ? 0 : Double(min(image.width, image.height)) * 0.0015) else { throw AppError("The painted area could not be read.") }
                let made: CGImage
                if useCloud {
                    let ai = try CloudAI.current(), out = prompt.isEmpty ? try await ai.erase(image, mask: mask) : try await ai.fill(image, mask: mask, prompt: prompt)
                    // Only the painted part changes; the rest keeps its own pixels.
                    made = try await inBackground {
                        guard let big = ImageKit.resized(out, to: ImageKit.size(image)), let soft = Painting.mask(s, width: image.width, height: image.height, soft: Double(min(image.width, image.height)) * 0.004),
                              let patch = ImageKit.applyMask(soft, to: big), let done = ImageKit.composite(patch, over: image) else { throw AppError("The result could not be put together.") }
                        return done
                    }
                } else { made = try await inBackground { try Inpaint.fill(image, mask: mask) } }
                past.append(image)
                if past.count > 12 { past.removeFirst() }
                self.image = made
                strokes = []
                Haptics.success()
            } catch { self.error = error.localizedDescription }
        }
    }
}

struct ExpandScreen: View {
    @State private var image: CGImage?
    @State private var ratio = 1.0
    @State private var scale = 0.75
    @State private var offset = CGSize.zero
    @State private var from: CGSize?
    @State private var words = ""
    @State private var cloud = AppSettings.shared.hasCloudKey
    @State private var result: CGImage?
    @State private var busy: String?
    @State private var error: String?
    private static let shapes: [(String, Double)] = [("Square", 1), ("4:5", 0.8), ("3:4", 0.75), ("9:16", 9.0 / 16), ("4:3", 4.0 / 3), ("16:9", 16.0 / 9)]

    var body: some View {
        PhotoTool(tool: .expand, busy: busy, error: $error, image: $image, hint: "Make room around a photo that is cut too tight", changed: { _ in result = nil; offset = .zero; scale = 0.75 }) {
            if let result { ImagePreview(image: result) } else if let image {
                GeometryReader { geo in
                    let box = fitted(CGSize(width: ratio, height: 1), in: geo.size), r = place(image, box)
                    ZStack(alignment: .topLeading) {
                        Checkerboard()
                        Image(decorative: image, scale: 1).resizable().frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
                    }
                    .frame(width: box.width, height: box.height).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous)).contentShape(Rectangle())
                    .gesture(DragGesture().onChanged { g in let f = from ?? offset; from = f; offset = CGSize(width: f.width + g.translation.width / box.width, height: f.height + g.translation.height / box.height) }.onEnded { _ in from = nil })
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
            }
        } controls: {
            if let result {
                HStack { Button("Change") { self.result = nil }.buttonStyle(.bordered).controlSize(.large); ResultActions(image: result, tool: .expand) }
            } else {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { ForEach(Self.shapes, id: \.0) { s in Button(s.0) { ratio = s.1; offset = .zero }.buttonStyle(.bordered).buttonBorderShape(.capsule).tint(ratio == s.1 ? .accentColor : .secondary) } } }
                LabeledSlider(title: "Photo size", value: $scale, range: 0.25...1)
                if AppSettings.shared.hasCloudKey {
                    Toggle("Use cloud AI", isOn: $cloud).font(.subheadline)
                    if cloud { TextField("What is around it? (optional)", text: $words).textFieldStyle(.roundedBorder) }
                }
                if !cloud || !AppSettings.shared.hasCloudKey { Text("On the device the edges are filled with texture from the photo. That suits plain walls, sky, floors and studio shots.").font(.caption).foregroundStyle(.secondary) }
                Button { run() } label: { Label("Extend", systemImage: "arrow.up.left.and.arrow.down.right").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).controlSize(.large)
            }
        }
    }

    private func place(_ i: CGImage, _ box: CGSize) -> CGRect {
        let f = fitted(ImageKit.size(i), in: box), w = f.width * scale, h = f.height * scale
        let x = min(max((box.width - w) / 2 + offset.width * box.width, 0), box.width - w), y = min(max((box.height - h) / 2 + offset.height * box.height, 0), box.height - h)
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private func run() {
        guard let image else { return }
        // The photo keeps its pixels, up to 2400 on the long side of the new picture.
        let one = place(image, CGSize(width: ratio, height: 1)), k = min(Double(image.height) / one.height, 2400 / max(ratio, 1)), W = Int(ratio * k), H = Int(k)
        let r = CGRect(x: one.minX * k, y: Double(H) - (one.maxY * k), width: one.width * k, height: one.height * k).integral
        guard r.width < Double(W) - 4 || r.height < Double(H) - 4 else { error = "The photo already fills this shape. Make it smaller or pick another shape."; return }
        let useCloud = cloud && AppSettings.shared.hasCloudKey, prompt = words
        busy = "Extending"
        Task {
            defer { busy = nil }
            do {
                if useCloud {
                    let (canvas, mask) = try await inBackground { try Extend.canvas(image, W, H, r) }, out = try await CloudAI.current().fill(canvas, mask: mask, prompt: prompt)
                    result = await backgroundValue { ImageKit.resized(out, to: CGSize(width: W, height: H)) }
                } else { result = try await inBackground { try Extend.fill(image, W, H, r) } }
                Haptics.success()
            } catch { self.error = error.localizedDescription }
        }
    }
}

nonisolated enum Extend {
    /// The photo at `r` on a larger canvas, with the space around it filled on the device. The subject isn't repeated there, it only goes on where the photo cuts it off.
    static func fill(_ image: CGImage, _ W: Int, _ H: Int, _ r: CGRect) throws -> CGImage {
        let (canvas, mask) = try canvas(image, W, H, r)
        return try Inpaint.fill(canvas, mask: mask, beyond: Inpaint.Beyond(photo: CGRect(x: r.minX, y: Double(H) - r.maxY, width: r.width, height: r.height), subject: subject(image, W, H, r)))
    }

    /// White over the subject.
    private static func subject(_ image: CGImage, _ W: Int, _ H: Int, _ r: CGRect) -> CGImage? {
        let small = ImageKit.downscaled(image, maxSide: 1024)
        guard let seg = try? SubjectSegmentation(small), let m = try? seg.mask(seg.allInstances),
              let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        c.setFillColor(gray: 0, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
        c.draw(m, in: r)
        return c.makeImage()
    }

    /// A canvas with the photo at `r`, and a mask that is white where something has to be made up.
    static func canvas(_ image: CGImage, _ W: Int, _ H: Int, _ r: CGRect) throws -> (CGImage, CGImage) {
        guard let c = ImageKit.context(width: W, height: H), let m = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { throw AppError("There isn't enough memory for this size.") }
        c.interpolationQuality = .high
        c.setFillColor(gray: 0.5, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
        c.draw(image, in: r)
        m.setFillColor(gray: 1, alpha: 1); m.fill(CGRect(x: 0, y: 0, width: W, height: H))
        m.setFillColor(gray: 0, alpha: 1)
        // A few pixels of the photo's edge are redrawn too, so no line shows.
        let e = max(4, (Double(max(image.width, image.height)) * 0.01).rounded()), left = r.minX <= 1 ? 0 : e, low = r.minY <= 1 ? 0 : e
        m.fill(CGRect(x: r.minX + left, y: r.minY + low, width: r.width - left - (r.maxX >= Double(W) - 1 ? 0 : e), height: r.height - low - (r.maxY >= Double(H) - 1 ? 0 : e)))
        guard let a = c.makeImage(), let b = m.makeImage() else { throw AppError("There isn't enough memory for this size.") }
        return (a, b)
    }
}

// MARK: - Quality

struct UpscaleScreen: View {
    @State private var image: CGImage?
    @State private var factor = 2
    @State private var engine = 0
    @State private var result: CGImage?
    @State private var busy: String?
    @State private var error: String?
    var body: some View {
        PhotoTool(tool: .upscale, busy: busy, error: $error, image: $image, hint: "For prints and shops that ask for large pictures", maxPixelSize: 4096, changed: { _ in result = nil }) {
            if let image, let result { CompareView(before: image, after: result) } else if let image { ImagePreview(image: image) }
        } controls: {
            if let image {
                Picker("Size", selection: $factor) { Text("2×").tag(2); Text("4×").tag(4) }.pickerStyle(.segmented)
                if AppSettings.shared.hasCloudKey { Picker("Made by", selection: $engine) { Text("This device").tag(0); Text("Cloud, fast").tag(1); Text("Cloud, best").tag(2) }.pickerStyle(.segmented) }
                let f = allowed(image)
                Text("\(image.width) × \(image.height) becomes \(image.width * f) × \(image.height * f)" + (f < factor ? ". Larger would not fit in memory." : "")).font(.footnote).foregroundStyle(.secondary)
                if let result { ResultActions(image: result, tool: .upscale) }
                Button { run(f) } label: { Label(result == nil ? "Upscale" : "Upscale again", systemImage: "arrow.up.right.square").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).controlSize(.large).disabled(f < 2)
            }
        }
    }
    /// Pictures stop at 8192 pixels a side, the largest a graphics chip takes in one piece everywhere.
    private func allowed(_ i: CGImage) -> Int { [factor, 2, 1].first { max(i.width, i.height) * $0 <= 8192 } ?? 1 }
    private func run(_ f: Int) {
        guard let image else { return }
        let e = engine
        busy = "Upscaling"
        Task {
            defer { busy = nil }
            do {
                if e == 0 || !AppSettings.shared.hasCloudKey { result = await backgroundValue { OnDeviceAI.upscale(image, factor: f) }; if result == nil { throw AppError("This picture could not be upscaled on the device.") } } else { result = try await CloudAI.current().upscale(image, factor: Double(f), max: e == 2) }
                Haptics.success()
            } catch { self.error = error.localizedDescription }
        }
    }
}

/// Settings of the on-device photo repair, each 0...1.
nonisolated struct RepairSettings: Hashable, Sendable {
    var noise = 0.4, sharpness = 0.5, light = 0.6, colour = 0.5, haze = 0.0
    func apply(_ image: CGImage) -> CGImage? {
        let box = CGRect(x: 0, y: 0, width: image.width, height: image.height), start = CIImage(cgImage: image)
        var i = start
        if noise > 0 { i = i.applyingFilter("CINoiseReduction", parameters: ["inputNoiseLevel": 0.06 * noise, "inputSharpness": 0.2]) }
        if light > 0 {
            var fixed = i
            for f in i.autoAdjustmentFilters(options: [.redEye: false, .crop: false, .level: false]) { f.setValue(fixed, forKey: kCIInputImageKey); fixed = f.outputImage ?? fixed }
            i = fixed.applyingFilter("CIDissolveTransition", parameters: [kCIInputTargetImageKey: i, kCIInputTimeKey: 1 - light])
        }
        if haze > 0 {
            // Haze takes contrast out of large areas. A very wide sharpening puts it back without harsh edges.
            i = i.clampedToExtent().applyingFilter("CIUnsharpMask", parameters: [kCIInputRadiusKey: Double(max(image.width, image.height)) * 0.02, kCIInputIntensityKey: 0.5 * haze]).cropped(to: box)
            i = FilterKind.controls(i, brightness: -0.03 * haze, saturation: 1 + 0.15 * haze, contrast: 1 + 0.08 * haze)
        }
        if colour > 0 { i = i.applyingFilter("CIVibrance", parameters: ["inputAmount": 0.7 * colour]) }
        if sharpness > 0 { i = i.applyingFilter("CISharpenLuminance", parameters: [kCIInputSharpnessKey: 0.9 * sharpness, kCIInputRadiusKey: 1.7]) }
        i = i.cropped(to: box)
        if ImageKit.hasAlpha(image) { i = i.applyingFilter("CISourceInCompositing", parameters: [kCIInputBackgroundImageKey: start]) }
        return ImageKit.ciContext.createCGImage(i, from: box, format: .RGBA8, colorSpace: ImageKit.sRGB)
    }
}

struct RestoreScreen: View {
    @State private var image: CGImage?
    @State private var small: CGImage?
    @State private var settings = RepairSettings()
    @State private var preview: CGImage?
    @State private var clouded: CGImage?
    @State private var busy: String?
    @State private var error: String?
    @State private var drawing: Task<Void, Never>?
    @State private var full: CGImage?
    var body: some View {
        PhotoTool(tool: .enhance, busy: busy, error: $error, image: $image, hint: "Old prints, dark rooms, blurry phones", changed: { load($0) }) {
            if let small, let after = clouded ?? preview { CompareView(before: small, after: after) } else if let image { ImagePreview(image: image) }
        } controls: {
            if clouded == nil {
                LabeledSlider(title: "Noise", value: $settings.noise, range: 0...1); LabeledSlider(title: "Sharpness", value: $settings.sharpness, range: 0...1)
                LabeledSlider(title: "Light", value: $settings.light, range: 0...1); LabeledSlider(title: "Colour", value: $settings.colour, range: 0...1); LabeledSlider(title: "Clear haze", value: $settings.haze, range: 0...1)
            }
            if AppSettings.shared.hasCloudKey {
                HStack {
                    Button("Rebuild detail") { cloud("Rebuilding detail") { try await CloudAI.current().upscale($0, factor: 2, max: true, creativity: 0.25, resemblance: 0.8) } }
                    Button("Repair and colour") { cloud("Repairing") { try await CloudAI.current().edit([$0], prompt: "Restore this photograph: remove scratches, stains, creases and noise, fix the exposure and give it natural colours. Keep every person, face, pose and object exactly the same.")[0] } }
                    if clouded != nil { Button("Back") { clouded = nil } }
                }.buttonStyle(.bordered).font(.subheadline)
            }
            if let done = clouded ?? full { ResultActions(image: done, tool: .enhance) } else { Button("Apply at full size") { finish() }.buttonStyle(.borderedProminent).controlSize(.large) }
        }
        .onChange(of: settings) { full = nil; draw() }
    }
    private func load(_ i: CGImage) { clouded = nil; full = nil; small = ImageKit.downscaled(i, maxSide: 1200); draw() }
    private func draw() {
        guard let small else { return }
        drawing?.cancel()
        let s = settings
        drawing = Task { try? await Task.sleep(for: .milliseconds(30)); guard !Task.isCancelled else { return }; let made = await backgroundValue { s.apply(small) }; if !Task.isCancelled { preview = made } }
    }
    private func finish() {
        guard let image else { return }
        busy = "Working at full size"
        let s = settings
        Task { full = await backgroundValue { s.apply(image) }; busy = nil; if full == nil { error = "This picture could not be drawn at full size." } }
    }
    private func cloud(_ label: String, _ work: @escaping (CGImage) async throws -> CGImage) {
        guard let image else { return }
        busy = label
        Task { defer { busy = nil }; do { clouded = try await work(image); Haptics.success() } catch { self.error = error.localizedDescription } }
    }
}

// MARK: - Colour and level

struct RecolorScreen: View {
    @State private var image: CGImage?
    @State private var found: SubjectSegmentation?
    @State private var mask: CGImage?
    @State private var strokes: [Stroke2D] = []
    @State private var settings = RecolorSettings()
    @State private var paint: RGBA?
    @State private var result: CGImage?
    @State private var brush = 0.08
    @State private var mode = 0
    @State private var words = ""
    @State private var busy: String?
    @State private var error: String?
    @State private var drawing: Task<Void, Never>?

    var body: some View {
        PhotoTool(tool: .recolor, busy: busy, error: $error, image: $image, hint: "A shirt, a wall, a car, or all of it", changed: { load($0) }) {
            if let image {
                PaintView(size: ImageKit.size(image), strokes: $strokes, brush: brush, erase: mode == 2, tapped: mode == 0 ? { tap($0) } : nil, finished: { draw() }) { Image(decorative: result ?? image, scale: 1).resizable() }
            }
        } controls: {
            Picker("Area", selection: $mode) { Text("Tap").tag(0); Text("Paint").tag(1); Text("Unpaint").tag(2) }.pickerStyle(.segmented)
            if mode == 0 { Text(mask == nil && strokes.isEmpty ? "The whole picture changes. Tap a subject, or paint, to change only that." : "Only the chosen part changes.").font(.footnote).foregroundStyle(.secondary) } else { BrushRow(size: $brush) }
            SwatchRow(title: "Paint it", selected: paint, clear: { paint = nil; draw() }) { paint = $0; draw() }
            ScrollView {
                VStack(spacing: 4) {
                    LabeledSlider(title: "Hue", value: $settings.hue, range: -180...180, format: { "\(Int($0))°" }); LabeledSlider(title: "Saturation", value: $settings.saturation, range: -1...1)
                    LabeledSlider(title: "Highlights", value: $settings.highlights, range: -1...1); LabeledSlider(title: "Midtones", value: $settings.midtones, range: -1...1); LabeledSlider(title: "Shadows", value: $settings.shadows, range: -1...1)
                    LabeledSlider(title: "Whites", value: $settings.whites, range: -1...1); LabeledSlider(title: "Blacks", value: $settings.blacks, range: -1...1)
                }
            }.frame(height: 120)
            if AppSettings.shared.hasCloudKey { PromptBar(text: $words, placeholder: "Or say it: make the jacket dark green") { cloud() } }
            if let result { HStack { Button { reset() } label: { Image(systemName: "arrow.counterclockwise") }.buttonStyle(.bordered).controlSize(.large).accessibilityLabel("Start over"); ResultActions(image: result, tool: .recolor) } }
        }
        .onChange(of: settings) { draw() }
    }

    private func load(_ i: CGImage) {
        reset(); found = nil
        Task { found = try? await inBackground { try SubjectSegmentation(i) } }
    }
    private func reset() { mask = nil; strokes = []; settings = RecolorSettings(); paint = nil; result = nil }
    private func tap(_ p: CGPoint) {
        guard let found, let n = found.instance(at: p) else { mask = nil; draw(); return }
        Haptics.tap()
        Task { mask = try? await inBackground { try found.mask(IndexSet(integer: n)) }; draw() }
    }
    private func draw() {
        guard let image, settings != RecolorSettings() || paint != nil else { result = nil; return }
        drawing?.cancel()
        let s = settings, c = paint, m = mask, k = strokes
        drawing = Task {
            try? await Task.sleep(for: .milliseconds(30))
            guard !Task.isCancelled else { return }
            let made = await backgroundValue { () -> CGImage? in
                let start = CIImage(cgImage: image)
                var i = s.apply(start)
                // The new colour takes the shape of the light on the old one.
                if let c { i = CIImage(color: CIColor(red: c.r, green: c.g, blue: c.b)).cropped(to: i.extent).applyingFilter("CIColorBlendMode", parameters: [kCIInputBackgroundImageKey: FilterKind.controls(i, brightness: (c.luminance - 0.5) * 0.35)]) }
                if m != nil || !k.isEmpty, let area = Painting.mask(k, width: image.width, height: image.height, over: m, soft: 1.5) {
                    i = i.applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: start, kCIInputMaskImageKey: CIImage(cgImage: area)])
                }
                return ImageKit.ciContext.createCGImage(i, from: start.extent, format: .RGBA8, colorSpace: ImageKit.sRGB)
            }
            if !Task.isCancelled { result = made }
        }
    }
    private func cloud() {
        guard let image else { return }
        busy = "Recolouring"
        let w = words
        Task { defer { busy = nil }; do { result = try await CloudAI.current().edit([image], prompt: "Change only the colour as described, keep material, light, texture and everything else the same: \(w)")[0] } catch { self.error = error.localizedDescription } }
    }
}

struct StraightenScreen: View {
    @State private var image: CGImage?
    @State private var angle = 0.0
    @State private var quarter = 0
    @State private var flipped = false
    @State private var busy: String?
    @State private var error: String?
    @State private var result: CGImage?
    @State private var unsure = false
    var body: some View {
        PhotoTool(tool: .straighten, busy: busy, error: $error, image: $image, hint: "It finds the horizon by itself", changed: { load($0) }) {
            if let result { ImagePreview(image: result) } else if let image {
                GeometryReader { geo in
                    let turned = quarter % 2 != 0, size = CGSize(width: turned ? image.height : image.width, height: turned ? image.width : image.height), fit = fitted(size, in: geo.size), a = abs(angle) * .pi / 180
                    // Zoomed just enough that no empty corner shows.
                    let zoom = max(cos(a) + sin(a) * fit.height / fit.width, cos(a) + sin(a) * fit.width / fit.height)
                    Image(decorative: image, scale: 1).resizable().frame(width: turned ? fit.height : fit.width, height: turned ? fit.width : fit.height)
                        .scaleEffect(x: flipped ? -1 : 1).rotationEffect(.degrees(Double(quarter) * 90 + angle)).scaleEffect(zoom)
                        .frame(width: fit.width, height: fit.height).clipped()
                        .overlay { Path { p in for n in 1..<6 { p.move(to: CGPoint(x: 0, y: fit.height * Double(n) / 6)); p.addLine(to: CGPoint(x: fit.width, y: fit.height * Double(n) / 6)); p.move(to: CGPoint(x: fit.width * Double(n) / 6, y: 0)); p.addLine(to: CGPoint(x: fit.width * Double(n) / 6, y: fit.height)) } }.stroke(.white.opacity(0.45), lineWidth: 0.6) }
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
            }
        } controls: {
            if let result { HStack { Button("Change") { self.result = nil }.buttonStyle(.bordered).controlSize(.large); ResultActions(image: result, tool: .straighten) } } else {
                LabeledSlider(title: "Angle", value: $angle, range: -30...30, format: { String(format: "%.1f°", $0) })
                HStack(spacing: 10) {
                    Button { if let image { load(image, asked: true) } } label: { Label("Auto", systemImage: "level") }
                    Button { quarter = (quarter + 1) % 4 } label: { Label("Turn", systemImage: "rotate.right") }
                    Button { flipped.toggle() } label: { Label("Mirror", systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right") }
                }.buttonStyle(.bordered)
                if unsure { Text("It's level already, or nothing in it shows what is level. Use the slider.").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                Button { run() } label: { Text("Apply").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).controlSize(.large)
            }
        }
    }
    private func load(_ i: CGImage, asked: Bool = false) {
        result = nil; unsure = false
        Task {
            let a = await backgroundValue { OnDeviceAI.horizonAngle(i) }
            withAnimation { angle = min(max(-(a ?? 0) * 180 / .pi, -30), 30); unsure = asked && a == nil }
        }
    }
    private func run() {
        guard let image else { return }
        let a = angle, q = quarter, f = flipped
        busy = "Straightening"
        Task {
            defer { busy = nil }
            result = await backgroundValue { () -> CGImage? in
                var i = CIImage(cgImage: image)
                if f { i = i.transformed(by: CGAffineTransform(scaleX: -1, y: 1)) }
                i = i.transformed(by: CGAffineTransform(rotationAngle: -Double(q) * .pi / 2))
                i = i.transformed(by: CGAffineTransform(translationX: -i.extent.minX, y: -i.extent.minY))
                guard let cg = ImageKit.ciContext.createCGImage(i, from: i.extent.integral, format: .RGBA8, colorSpace: ImageKit.sRGB) else { return nil }
                return abs(a) < 0.05 ? cg : ImageKit.rotated(cg, radians: -a * .pi / 180, cropToFill: true)
            }
            if result == nil { error = "This picture could not be turned." }
        }
    }
}
