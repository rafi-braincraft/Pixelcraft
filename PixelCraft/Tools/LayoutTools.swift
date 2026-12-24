import PhotosUI
import SwiftUI

/// Picks a canvas size, for a photo or for an empty design.
struct CanvasSizeScreen: View {
    let tool: ToolID
    @Environment(AppModel.self) private var app
    @State private var image: CGImage?
    @State private var fill = true
    @State private var width = "1080"
    @State private var height = "1080"
    @State private var error: String?
    private var resizing: Bool { tool == .resize }

    var body: some View {
        ToolScreen(tool: tool, error: $error) {
            if resizing, image == nil { VStack { PhotoDropZone(subtitle: tool.subtitle, symbol: tool.symbol, maxPixelSize: 4096) { image = $0 }; Spacer() }.padding() } else {
                ScrollView {
                    VStack(spacing: 18) {
                        if let image {
                            Image(decorative: image, scale: 1).resizable().scaledToFit().frame(maxHeight: 180).clipShape(RoundedRectangle(cornerRadius: 12))
                            Picker("Fit", selection: $fill) { Text("Fill the canvas").tag(true); Text("Show all of it").tag(false) }.pickerStyle(.segmented)
                        }
                        HStack(spacing: 8) {
                            TextField("Width", text: $width).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                            Text("×").foregroundStyle(.secondary)
                            TextField("Height", text: $height).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                            Button("Use") {
                                guard let w = Double(width), let h = Double(height), w >= 16, h >= 16, max(w, h) <= CanvasPreset.maxSide else { error = "Use sides from 16 to \(Int(CanvasPreset.maxSide)) pixels."; return }
                                go(CGSize(width: w, height: h))
                            }.buttonStyle(.borderedProminent)
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 16) {
                            ForEach(CanvasPreset.all) { p in
                                Button { go(CGSize(width: p.width, height: p.height)) } label: {
                                    VStack(spacing: 8) {
                                        let box = fitted(CGSize(width: p.width, height: p.height), in: CGSize(width: 74, height: 74))
                                        RoundedRectangle(cornerRadius: 7).fill(Color(.secondarySystemBackground)).overlay { RoundedRectangle(cornerRadius: 7).stroke(.gray.opacity(0.35)) }.frame(width: box.width, height: box.height).overlay { Image(systemName: p.symbol).foregroundStyle(tool.color) }.frame(height: 78)
                                        Text(p.name).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                                        Text("\(Int(p.width)) × \(Int(p.height))").font(.caption2).foregroundStyle(.secondary)
                                    }.frame(maxWidth: .infinity)
                                }.buttonStyle(.plain)
                            }
                        }
                    }.padding()
                }.scrollDismissesKeyboard(.interactively)
            }
        }
    }

    private func go(_ size: CGSize) {
        guard let image else { app.openEditor(AppModel.project(canvas: size)); return }
        var s = AppModel.project(canvas: size, image: image, background: ImageKit.isCutout(image) ? .transparent : .color(.white), name: "Resized", fit: 1)
        let k = fill ? max(size.width / Double(image.width), size.height / Double(image.height)) : min(size.width / Double(image.width), size.height / Double(image.height))
        if !s.project.layers.isEmpty { s.project.layers[0].size = CGSize(width: Double(image.width) * k, height: Double(image.height) * k); s.project.layers[0].center = CGPoint(x: size.width / 2, y: size.height / 2) }
        app.openEditor(s)
    }
}

/// Photo grids, each cell in units of the canvas.
nonisolated enum CollageGrid {
    private static func rows(_ counts: [Int]) -> [CGRect] {
        counts.enumerated().flatMap { r, n in (0..<n).map { CGRect(x: Double($0) / Double(n), y: Double(r) / Double(counts.count), width: 1 / Double(n), height: 1 / Double(counts.count)) } }
    }
    private static func turned(_ r: [CGRect]) -> [CGRect] { r.map { CGRect(x: $0.minY, y: $0.minX, width: $0.height, height: $0.width) } }
    /// One big cell beside or above the rest.
    private static func lead(_ n: Int, _ part: Double) -> [CGRect] {
        [CGRect(x: 0, y: 0, width: 1, height: part)] + (0..<n - 1).map { CGRect(x: Double($0) / Double(n - 1), y: part, width: 1 / Double(n - 1), height: 1 - part) }
    }
    static func layouts(_ n: Int) -> [[CGRect]] {
        switch n {
        case ...1: return [[CGRect(x: 0, y: 0, width: 1, height: 1)]]
        case 2: return [rows([1, 1]), rows([2]), lead(2, 0.66), turned(lead(2, 0.66))]
        case 3: return [lead(3, 0.6), turned(lead(3, 0.6)), rows([1, 1, 1]), rows([3]), rows([2, 1]), turned(rows([2, 1]))]
        case 4: return [rows([2, 2]), lead(4, 0.64), turned(lead(4, 0.64)), rows([1, 2, 1]), rows([4]), rows([3, 1])]
        case 5: return [rows([2, 3]), rows([3, 2]), turned(rows([2, 3])), lead(5, 0.62), rows([1, 2, 2]), rows([2, 1, 2])]
        case 6: return [rows([2, 2, 2]), rows([3, 3]), rows([1, 2, 3]), lead(6, 0.6), rows([3, 1, 2])]
        case 7: return [rows([2, 3, 2]), rows([3, 1, 3]), turned(rows([2, 3, 2])), rows([1, 3, 3])]
        case 8: return [rows([2, 2, 2, 2]), rows([3, 2, 3]), turned(rows([3, 2, 3]))]
        default: return [rows([3, 3, 3]), rows([2, 3, 4]), rows([4, 1, 4])]
        }
    }

    /// A design with every photo cropped to fill its cell, so each one can still be moved in the editor.
    static func project(_ images: [CGImage], cells: [CGRect], canvas: CGSize, gap: Double, corner: Double, background: Fill) throws -> Project {
        var p = Project(name: "Collage", width: canvas.width, height: canvas.height, background: background)
        let g = gap * min(canvas.width, canvas.height)
        for (n, c) in cells.enumerated() where n < images.count {
            let box = CGRect(x: g / 2 + c.minX * (canvas.width - g), y: g / 2 + c.minY * (canvas.height - g), width: c.width * (canvas.width - g), height: c.height * (canvas.height - g)).insetBy(dx: g / 2, dy: g / 2)
            guard box.width > 4, box.height > 4 else { continue }
            var l = Layer(name: "Photo \(n + 1)", content: .image(try AssetStore.save(images[n])), center: CGPoint(x: box.midX, y: box.midY), size: box.size)
            l.fit = .fill
            l.cornerRadius = corner
            l.replaceable = true
            p.layers.append(l)
        }
        return p
    }
}

struct CollageScreen: View {
    @Environment(AppModel.self) private var app
    @State private var picked: [PhotosPickerItem] = []
    @State private var images: [CGImage] = []
    @State private var layout = 0
    @State private var gap = 0.02
    @State private var corner = 0.0
    @State private var shape = CanvasPreset.all[0]
    @State private var back = RGBA.white
    @State private var busy: String?
    @State private var error: String?

    var body: some View {
        ToolScreen(tool: .collage, busy: busy, error: $error) {
            VStack(spacing: 14) {
                if images.isEmpty {
                    PhotosPicker(selection: $picked, maxSelectionCount: 9, selectionBehavior: .ordered, matching: .images) {
                        VStack(spacing: 14) { Image(systemName: "square.grid.2x2").font(.system(size: 44, weight: .light)); Text("Choose 2 to 9 photos").font(.headline) }.frame(maxWidth: .infinity, minHeight: 240)
                            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [7, 6])).foregroundStyle(.tertiary)).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Spacer()
                } else {
                    let cells = CollageGrid.layouts(images.count), now = cells[min(layout, cells.count - 1)]
                    GeometryReader { geo in
                        let box = fitted(CGSize(width: shape.width, height: shape.height), in: geo.size), short = min(box.width, box.height), g = gap * short
                        ZStack(alignment: .topLeading) {
                            Rectangle().fill(back.color)
                            ForEach(now.indices, id: \.self) { n in
                                let c = now[n], w = max(c.width * (box.width - g) - g, 1), h = max(c.height * (box.height - g) - g, 1)
                                Image(decorative: images[n], scale: 1).resizable().scaledToFill().frame(width: w, height: h).clipShape(RoundedRectangle(cornerRadius: corner * min(w, h)))
                                    .contentShape(Rectangle()).draggable(String(n)) { Image(decorative: images[n], scale: 1).resizable().scaledToFill().frame(width: 80, height: 80).clipped() }
                                    .dropDestination(for: String.self) { s, _ in guard let f = s.first.flatMap(Int.init), images.indices.contains(f), f != n else { return false }; images.swapAt(f, n); return true }
                                    .offset(x: g + c.minX * (box.width - g), y: g + c.minY * (box.height - g))
                            }
                        }.frame(width: box.width, height: box.height).clipped().position(x: geo.size.width / 2, y: geo.size.height / 2)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(cells.indices, id: \.self) { i in
                                Button { withAnimation(.snappy) { layout = i } } label: {
                                    Canvas { c, s in for r in cells[i] { c.fill(Path(roundedRect: CGRect(x: r.minX * s.width, y: r.minY * s.height, width: r.width * s.width, height: r.height * s.height).insetBy(dx: 1.5, dy: 1.5), cornerRadius: 2), with: .color(i == layout ? .accentColor : .gray)) } }.frame(width: 44, height: 44)
                                }.buttonStyle(.plain).accessibilityLabel("Layout \(i + 1)")
                            }
                        }
                    }.frame(height: 46)
                    LabeledSlider(title: "Gap", value: $gap, range: 0...0.08, format: { String(format: "%.0f", $0 * 1000) })
                    LabeledSlider(title: "Corners", value: $corner, range: 0...0.5)
                    SwatchRow(title: "Backdrop", selected: back) { back = $0 }
                    HStack(spacing: 10) {
                        Menu { ForEach(CanvasPreset.all.prefix(5)) { p in Button(p.name) { shape = p } } } label: { Label(shape.name, systemImage: shape.symbol).frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                        Button { open(now) } label: { Label("Edit and save", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                    }.controlSize(.large)
                }
            }.padding()
        } trailing: { if !images.isEmpty { PhotosPicker(selection: $picked, maxSelectionCount: 9, selectionBehavior: .ordered, matching: .images) { Text("Photos") } } }
        .onAppear { if images.isEmpty { images = Check.photos } }
        .onChange(of: picked) {
            guard !picked.isEmpty else { return }
            let p = picked
            busy = "Loading photos"
            Task { images = await MediaIO.loadImages(p, maxPixelSize: 2000); layout = 0; busy = nil; picked = [] }
        }
    }

    private func open(_ cells: [CGRect]) {
        let i = images, c = CGSize(width: shape.width, height: shape.height), g = gap, r = corner, b = back
        busy = "Opening"
        Task { defer { busy = nil }; do { app.openEditor(try await inBackground { try CollageGrid.project(i, cells: cells, canvas: c, gap: g, corner: r, background: .color(b)) }) } catch { self.error = error.localizedDescription } }
    }
}

/// One wide design cut into slides, or matching pictures that stay separate.
struct PhotoSetScreen: View {
    let tool: ToolID
    @Environment(AppModel.self) private var app
    @State private var picked: [PhotosPickerItem] = []
    @State private var images: [CGImage] = []
    @State private var look = 0
    @State private var tall = true
    @State private var back = RGBA.palette[13]
    @State private var busy: String?
    @State private var error: String?
    @State private var saved = false
    private var wide: Bool { tool == .carousel }
    private var looks: [String] { wide ? ["Running panorama", "Overlapping", "Framed", "Full slides"] : ["Framed", "Rounded", "Full"] }
    private var page: CGSize { CGSize(width: 1080, height: tall ? 1350 : 1080) }

    var body: some View {
        ToolScreen(tool: tool, busy: busy, error: $error) {
            VStack(spacing: 14) {
                if images.isEmpty {
                    PhotosPicker(selection: $picked, maxSelectionCount: wide ? 20 : 10, selectionBehavior: .ordered, matching: .images) {
                        VStack(spacing: 14) { Image(systemName: tool.symbol).font(.system(size: 44, weight: .light)); Text(wide ? "Choose 2 to 20 photos" : "Choose 2 to 10 photos").font(.headline); Text(tool.subtitle).font(.subheadline).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, minHeight: 240)
                            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [7, 6])).foregroundStyle(.tertiary)).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Spacer()
                } else {
                    GeometryReader { geo in
                        let k = min(geo.size.height / page.height, geo.size.width * 0.72 / page.width), boxes = Self.boxes(images, page: page, look: look, wide: wide), n = Self.pages(images.count, look: look, wide: wide)
                        ScrollView(.horizontal) {
                            ZStack(alignment: .topLeading) {
                                Rectangle().fill(back.color)
                                ForEach(boxes.indices, id: \.self) { i in
                                    let b = boxes[i]
                                    Image(decorative: images[i], scale: 1).resizable().scaledToFill().frame(width: b.width * k, height: b.height * k).clipShape(RoundedRectangle(cornerRadius: rounding * min(b.width, b.height) * k)).offset(x: b.minX * k, y: b.minY * k)
                                }
                                ForEach(1..<max(n, 2), id: \.self) { i in if i < n { Rectangle().fill(.white.opacity(0.7)).frame(width: 1).offset(x: page.width * Double(i) * k) } }
                            }.frame(width: page.width * Double(n) * k, height: page.height * k)
                        }.frame(height: page.height * k).frame(maxHeight: .infinity)
                    }
                    ChipRow(items: Array(looks.indices), title: { looks[$0] }, selection: Binding(get: { look }, set: { look = $0 ?? look; saved = false })).padding(.horizontal, -16)
                    Picker("Shape", selection: $tall) { Text("4:5").tag(true); Text("Square").tag(false) }.pickerStyle(.segmented)
                    SwatchRow(title: "Backdrop", selected: back) { back = $0; saved = false }
                    HStack(spacing: 10) {
                        Button { save() } label: { Label(saved ? "Saved" : Self.pages(images.count, look: look, wide: wide) == 1 ? "Save" : "Save all \(Self.pages(images.count, look: look, wide: wide))", systemImage: saved ? "checkmark" : "arrow.down.to.line").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                        Button { make { app.openEditor($0) } } label: { Label("Edit", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                    }.controlSize(.large)
                }
            }.padding()
        } trailing: { if !images.isEmpty { PhotosPicker(selection: $picked, maxSelectionCount: wide ? 20 : 10, selectionBehavior: .ordered, matching: .images) { Text("Photos") } } }
        .onAppear { if images.isEmpty { images = Check.photos } }
        .onChange(of: picked) {
            guard !picked.isEmpty else { return }
            let p = picked
            busy = "Loading photos"
            Task { images = await MediaIO.loadImages(p, maxPixelSize: 1800); busy = nil; picked = []; saved = false }
        }
        .onChange(of: tall) { saved = false }
    }

    private var rounding: Double { !wide && look == 1 ? 0.06 : 0 }

    static func pages(_ n: Int, look: Int, wide: Bool) -> Int { !wide || look >= 2 ? n : look == 0 ? max(Int((Double(n) * 0.8).rounded(.up)), 2) : max(Int((Double(n) * 0.7).rounded(.up)), 2) }

    /// Where every photo sits on the wide canvas.
    static func boxes(_ images: [CGImage], page: CGSize, look: Int, wide: Bool) -> [CGRect] {
        let n = images.count, W = page.width * Double(pages(n, look: look, wide: wide)), H = page.height
        if !wide || look >= 2 {
            let m = (wide && look == 3) || (!wide && look == 2) ? 0 : page.width * 0.07
            return (0..<n).map { CGRect(x: Double($0) * page.width, y: 0, width: page.width, height: H).insetBy(dx: m, dy: m) }
        }
        if look == 0 {
            // Photos of different widths in one strip, so most of them cross a slide edge.
            let g = page.width * 0.025, shapes = images.map { min(max(Double($0.width) / Double($0.height), 0.7), 1.5) }, k = (W - g * Double(n + 1)) / shapes.reduce(0, +)
            var x = g
            return shapes.map { s in let r = CGRect(x: x, y: g, width: s * k, height: H - 2 * g); x += s * k + g; return r }
        }
        let step = W / Double(n), w = step * 1.12
        return (0..<n).map { i in let h = min(w * 1.25, H * 0.66); return CGRect(x: min(max(Double(i) * step - w * 0.06, 0), W - w), y: i % 2 == 0 ? H * 0.06 : H * 0.94 - h, width: w, height: h) }
    }

    private func make(_ then: @escaping (Project) async -> Void) {
        let i = images, b = Self.boxes(images, page: page, look: look, wide: wide), n = Self.pages(images.count, look: look, wide: wide), size = page, bg = back, r = rounding, name = tool.title
        busy = "Putting it together"
        Task {
            defer { busy = nil }
            do {
                let p = try await inBackground { () -> Project in
                    var p = Project(name: name, width: size.width * Double(n), height: size.height, background: .color(bg))
                    for (k, box) in b.enumerated() { var l = Layer(name: "Photo \(k + 1)", content: .image(try AssetStore.save(i[k])), center: CGPoint(x: box.midX, y: box.midY), size: box.size); l.fit = .fill; l.cornerRadius = r; l.replaceable = true; p.layers.append(l) }
                    p.pages = n
                    return p
                }
                await then(p)
            } catch { self.error = error.localizedDescription }
        }
    }
    private func save() {
        make { p in
            guard let full = await CanvasRenderer.render(p, scale: 1) else { error = "The pictures could not be drawn."; return }
            do { for s in CanvasRenderer.pages(full, count: p.pages) { try await MediaIO.saveImage(s, png: false) }; saved = true; Haptics.success() } catch { self.error = error.localizedDescription }
        }
    }
}

struct QRScreen: View {
    @Environment(AppModel.self) private var app
    @State private var text = ""
    @State private var color = RGBA.black
    @State private var back: RGBA? = .white
    @State private var error: String?
    var body: some View {
        ToolScreen(tool: .qrCode, error: $error) {
            VStack(spacing: 18) {
                TextField("https://", text: $text).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL).textFieldStyle(.roundedBorder)
                if let i = image { ImagePreview(image: i).frame(maxHeight: 320) } else { ContentUnavailableView("Type a link or some text", systemImage: "qrcode") }
                SwatchRow(title: "Code", selected: color) { color = $0 }
                SwatchRow(title: "Backdrop", selected: back, clear: { back = nil }) { back = $0 }
                if weak { Label("Scanners need a dark code on a light backdrop.", systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.orange) }
                Spacer()
                if let i = image {
                    ResultActions(image: i, tool: .qrCode)
                    Button("Add to a design") { var s = AppModel.project(canvas: CGSize(width: 1080, height: 1080)); let l = Layer(name: "QR Code", content: .qr(text, color), center: CGPoint(x: 540, y: 540), size: CGSize(width: 620, height: 620)); s.project.layers = [l]; s.selectLayer = l.id; app.openEditor(s) }
                }
            }.padding()
        }
    }
    private var weak: Bool { let b = back?.luminance ?? 1; return b - color.luminance < 0.4 }
    private var image: CGImage? {
        guard !text.isEmpty, let code = OnDeviceAI.qrCode(text, color: color.cgColor, pixels: 1000) else { return nil }
        guard let c = ImageKit.context(width: 1160, height: 1160) else { return code }
        // A quiet edge around the code is part of the standard.
        if let back { c.setFillColor(back.cgColor); c.fill(CGRect(x: 0, y: 0, width: 1160, height: 1160)) }
        c.interpolationQuality = .none
        c.draw(code, in: CGRect(x: 80, y: 80, width: 1000, height: 1000))
        return c.makeImage()
    }
}
