import PhotosUI
import SwiftUI

/// The design editor: canvas on top, the open panel under it, and the strip of tools at the bottom.
struct EditorView: View {
    @State private var model: EditorModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var editing: UUID?
    @State private var exporting = false
    @State private var renaming = false
    @State private var name = ""
    @State private var cropping: CropJob?
    @State private var tool: LayerTool?
    @State private var picking: PhotoTarget?
    @State private var picked: PhotosPickerItem?
    @State private var note: String?

    private enum PhotoTarget: Equatable { case new, replace(UUID), background }
    private struct LayerTool: Identifiable { let id = UUID(); var tool: ToolID; var layer: UUID; var image: CGImage }
    struct CropJob: Identifiable { let id: UUID; var image: CGImage; var rect: CGRect }

    init(session: EditorSession) { _model = State(initialValue: EditorModel(session)); Check.count() }

    var body: some View {
        VStack(spacing: 0) {
            top
            CanvasView(model: model, editText: { editing = $0 }, fill: { picking = .replace($0) })
                .overlay(alignment: .top) { if model.offerCutout != nil { offer } }
                .overlay { if let b = model.busy { BusyOverlay(label: b) } }
            if model.playing == nil {
                if let p = model.panel, !p.needsLayer || model.selected != nil {
                    PanelHost(model: model, panel: p, pickBackground: { picking = .background }, pickPhoto: { picking = .new }, editText: { editing = model.selection }) { model.panel = nil }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                if model.panel == nil, model.busy == nil { SuggestionBar(model: model).transition(.opacity) }
                strip
            }
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .onAppear { model.start() }
        .animation(.snappy(duration: 0.25), value: model.panel)
        .animation(.snappy(duration: 0.25), value: model.selection)
        .photosPicker(isPresented: Binding(get: { picking != nil && picked == nil }, set: { if !$0, picked == nil { Task { try? await Task.sleep(for: .milliseconds(400)); if picked == nil { picking = nil } } } }), selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item, let target = picking else { return }
            Task {
                model.busy = "Opening photo"
                let image = await MediaIO.loadImage(item, maxPixelSize: 4096)
                model.busy = nil
                picked = nil
                picking = nil
                guard let image else { model.error = "This photo could not be opened."; return }
                switch target {
                case .new: await model.addImage(image)
                case .replace(let id): await model.replace(id, with: image)
                case .background:
                    if let id = await backgroundValue({ try? AssetStore.save(image) }) { model.change { $0.background = .image(id) } }
                }
            }
        }
        .sheet(isPresented: $exporting) { ExportSheet(model: model) }
        .sheet(item: Binding(get: { editing.flatMap { model.project.layer($0) } }, set: { if $0 == nil { editing = nil } })) { l in
            TextEntrySheet(text: l.text?.text ?? "") { words in model.selection = l.id; model.editText { $0.text = words } } remove: { model.delete(l.id) }
        }
        .fullScreenCover(item: $cropping) { job in CropView(image: job.image, start: job.rect) { model.setCrop(job.id, $0) } }
        .fullScreenCover(item: $tool) { t in
            ToolHost(tool: t.tool).environment(\.handoff, ToolHandoff(image: t.image) { made in
                do { try model.use(made, in: t.layer); model.selection = t.layer } catch { model.error = error.localizedDescription }
                tool = nil
            })
        }
        .alert("Rename design", isPresented: $renaming) {
            TextField("Name", text: $name)
            Button("Save") { model.rename(name) }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Something went wrong", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) { Button("OK", role: .cancel) {} } message: { Text(model.error ?? "") }
        .onChange(of: phase) { if phase != .active { model.save() } }
        .onDisappear { model.close() }
        .statusBarHidden(false)
    }

    // MARK: Top

    private var top: some View {
        HStack(spacing: 4) {
            icon("chevron.left", "Close") { model.close(); dismiss() }
            Menu {
                Button("Rename", systemImage: "pencil") { name = model.project.name; renaming = true }
                Toggle("Line things up", systemImage: "ruler", isOn: Binding(get: { model.snaps }, set: { model.snaps = $0 }))
                Toggle("Show grid", systemImage: "grid", isOn: Binding(get: { model.showGrid }, set: { model.showGrid = $0 }))
                Button("Save as template", systemImage: "square.on.square.badge.person.crop") {
                    Task {
                        ProjectStore.shared.saveAsTemplate(model.project, thumbnail: await CanvasRenderer.thumbnail(model.project))
                        Haptics.success()
                        note = "Saved under Templates."
                    }
                }
            } label: {
                HStack(spacing: 4) { Text(model.project.name).font(.subheadline.weight(.semibold)).lineLimit(1); Image(systemName: "chevron.down").font(.caption2.weight(.bold)) }.foregroundStyle(.primary).frame(height: 44)
            }
            Spacer(minLength: 4)
            icon("arrow.uturn.backward", "Undo") { model.undo() }.disabled(model.undos.isEmpty)
            icon("arrow.uturn.forward", "Redo") { model.redo() }.disabled(model.redos.isEmpty)
            if model.project.isAnimated { icon(model.playing == nil ? "play.fill" : "stop.fill", model.playing == nil ? "Play animation" : "Stop") { model.playing == nil ? model.play() : model.stop() } }
            Button { model.selection = nil; exporting = true } label: { Text("Export").font(.subheadline.weight(.semibold)).padding(.horizontal, 4) }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).disabled(model.project.layers.isEmpty && model.project.background == .transparent)
        }
        .padding(.horizontal, 10).frame(height: 52)
        .alert("Done", isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button("OK") {} } message: { Text(note ?? "") }
    }
    private func icon(_ symbol: String, _ label: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: symbol).font(.body.weight(.medium)).frame(width: 40, height: 44).contentShape(Rectangle()) }.accessibilityLabel(label)
    }

    private var offer: some View {
        HStack(spacing: 10) {
            Text("Remove its background?").font(.subheadline.weight(.medium))
            Button("Cut out") { if let id = model.offerCutout { model.offerCutout = nil; Task { await model.cutOut(id) } } }.buttonStyle(.borderedProminent)
            Button("Keep") { model.offerCutout = nil }.buttonStyle(.bordered)
        }
        .controlSize(.small).padding(10).background(.regularMaterial, in: Capsule()).padding(.top, 8)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    // MARK: Strip

    private var strip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                if let l = model.selected { actions(l) }
                ForEach(EditorPanel.strip(for: model.selected)) { p in
                    item(p.title, p.symbol, on: model.panel == p) { model.panel = model.panel == p ? nil : p }
                }
                if model.selected != nil { item("Duplicate", "plus.square.on.square") { model.duplicate() }; item("Delete", "trash") { model.delete() } }
            }
            .padding(.horizontal, 8)
        }
        .frame(height: 64)
        .background(.bar)
        .id(model.selected.map { String(describing: EditorPanel.strip(for: $0)) } ?? "none")
    }

    @ViewBuilder private func actions(_ l: Layer) -> some View {
        if l.isText { item("Words", "keyboard") { editing = l.id } }
        if l.isImage {
            item("Replace", "photo.on.rectangle") { picking = .replace(l.id) }
            item("Cut out", "person.and.background.dotted") { Task { await model.cutOut(l.id) } }
            item("Crop", "crop") { Task { if let a = l.imageAsset, let i = await backgroundValue({ AssetStore.load(a) }) { cropping = CropJob(id: l.id, image: i, rect: l.crop ?? CGRect(x: 0, y: 0, width: 1, height: 1)) } } }
            Menu {
                ForEach([ToolID.retouch, .recolor, .expand, .upscale, .enhance, .removeBackground, .aiEdit]) { t in
                    Button(t.title, systemImage: t.symbol) { Task { if let i = await model.source(l.id) { tool = LayerTool(tool: t, layer: l.id, image: i) } } }
                }
            } label: { face("Retouch", "wand.and.sparkles", false) }
        }
    }
    private func item(_ title: String, _ symbol: String, on: Bool = false, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { face(title, symbol, on) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func face(_ title: String, _ symbol: String, _ on: Bool) -> some View {
        VStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 18, weight: .medium)).frame(height: 22)
            Text(title).font(.caption2.weight(.medium)).lineLimit(1)
        }
        .foregroundStyle(on ? Color.accentColor : .primary)
        .frame(minWidth: 62, minHeight: 56).contentShape(Rectangle())
    }
}

/// Types the words of a text layer. The on-device writer can suggest some.
struct TextEntrySheet: View {
    @State var text: String
    let save: (String) -> Void
    let remove: () -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Bool
    @State private var writing = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                TextEditor(text: $text).font(.title3).focused($focus).scrollContentBackground(.hidden).padding(10)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                HStack {
                    Button { write() } label: { Label(writing ? "Writing" : "Make it catchier", systemImage: "sparkles") }.buttonStyle(.bordered).disabled(writing || !Writer.isAvailable || text.isEmpty)
                    Spacer()
                    Button("Delete text", role: .destructive) { remove(); dismiss() }.buttonStyle(.bordered)
                }
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                else if !Writer.isAvailable { Text(Writer.unavailableMessage).font(.footnote).foregroundStyle(.secondary) }
            }
            .padding()
            .navigationTitle("Words").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { save(text); dismiss() }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear { focus = true }
    }

    private func write() {
        writing = true
        error = nil
        Task {
            do { text = try await Writer.write(instructions: "You write short, punchy words for posters and product pictures. Reply with one line of at most six words. No quotes, no emoji.", prompt: "Make this catchier: \(text)") } catch { self.error = error.localizedDescription }
            writing = false
        }
    }
}

/// Crops a picture with a frame that can be dragged by its corners, its sides and its middle.
struct CropView: View {
    let image: CGImage
    let done: (CGRect) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var rect: CGRect
    @State private var ratio: Double?
    @State private var from: CGRect?

    init(image: CGImage, start: CGRect, done: @escaping (CGRect) -> Void) {
        self.image = image
        self.done = done
        _rect = State(initialValue: start)
    }
    private static let shapes: [(String, Double?)] = [("Free", nil), ("Square", 1), ("4:5", 0.8), ("5:4", 1.25), ("3:4", 0.75), ("4:3", 4.0 / 3), ("9:16", 9.0 / 16), ("16:9", 16.0 / 9)]

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                GeometryReader { geo in
                    let size = fitted(ImageKit.size(image), in: CGSize(width: geo.size.width - 40, height: geo.size.height - 40))
                    let r = CGRect(x: rect.minX * size.width, y: rect.minY * size.height, width: rect.width * size.width, height: rect.height * size.height)
                    ZStack(alignment: .topLeading) {
                        if ImageKit.hasAlpha(image) { Checkerboard() }
                        Image(decorative: image, scale: 1).resizable()
                        Path { p in p.addRect(CGRect(origin: .zero, size: size)); p.addRect(r) }.fill(.black.opacity(0.55), style: FillStyle(eoFill: true)).allowsHitTesting(false)
                        Path { p in
                            for n in 1..<3 {
                                p.move(to: CGPoint(x: r.minX + r.width * Double(n) / 3, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + r.width * Double(n) / 3, y: r.maxY))
                                p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * Double(n) / 3)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * Double(n) / 3))
                            }
                        }.stroke(.white.opacity(0.5), lineWidth: 0.6).allowsHitTesting(false)
                        Rectangle().stroke(.white, lineWidth: 2).contentShape(Rectangle()).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY).gesture(drag(size, 0, 0))
                        ForEach(0..<8, id: \.self) { n in
                            let x = [-1, 0, 1, 1, 1, 0, -1, -1][n], y = [-1, -1, -1, 0, 1, 1, 1, 0][n]
                            Capsule().fill(.white).frame(width: x == 0 ? 26 : y == 0 ? 6 : 16, height: y == 0 ? 26 : x == 0 ? 6 : 16)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                                .position(x: r.midX + Double(x) * r.width / 2, y: r.midY + Double(y) * r.height / 2)
                                .gesture(drag(size, x, y))
                        }
                    }
                    .frame(width: size.width, height: size.height)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Self.shapes, id: \.0) { s in
                            Button(s.0) { ratio = s.1; if let v = s.1 { shape(v) } else { rect = CGRect(x: 0, y: 0, width: 1, height: 1) } }
                                .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(ratio == s.1 ? .accentColor : .secondary)
                        }
                    }.padding(.horizontal)
                }.padding(.bottom, 10)
            }
            .navigationTitle("Crop").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { done(rect); dismiss() } }
            }
        }
    }

    /// The largest frame of this shape around the middle of the current one.
    private func shape(_ v: Double) {
        let unit = v * Double(image.height) / Double(image.width)
        let w = min(1, unit), h = w / unit
        rect = CGRect(x: min(max(rect.midX - w / 2, 0), 1 - w), y: min(max(rect.midY - h / 2, 0), 1 - h), width: w, height: h)
    }

    /// `x` and `y` say which side moves: -1, 0 or 1. Both 0 moves the whole frame.
    private func drag(_ size: CGSize, _ x: Int, _ y: Int) -> some Gesture {
        DragGesture(minimumDistance: 1).onChanged { g in
            let f = from ?? rect, dx = g.translation.width / size.width, dy = g.translation.height / size.height
            from = f
            guard x != 0 || y != 0 else {
                rect.origin = CGPoint(x: min(max(f.minX + dx, 0), 1 - f.width), y: min(max(f.minY + dy, 0), 1 - f.height))
                return
            }
            let least = 0.05
            var l = f.minX, r = f.maxX, t = f.minY, b = f.maxY
            if x < 0 { l = min(max(l + dx, 0), r - least) } else if x > 0 { r = max(min(r + dx, 1), l + least) }
            if y < 0 { t = min(max(t + dy, 0), b - least) } else if y > 0 { b = max(min(b + dy, 1), t + least) }
            if let ratio {
                let unit = ratio * Double(image.height) / Double(image.width)
                var w = r - l, h = b - t
                if x == 0 { w = h * unit } else { h = w / unit }
                let room = CGSize(width: x < 0 ? r : x > 0 ? 1 - l : 1, height: y < 0 ? b : y > 0 ? 1 - t : 1), k = min(1, room.width / w, room.height / h)
                w *= k; h *= k
                if x < 0 { l = r - w } else if x > 0 { r = l + w } else { l = min(max(f.midX - w / 2, 0), 1 - w); r = l + w }
                if y < 0 { t = b - h } else if y > 0 { b = t + h } else { t = min(max(f.midY - h / 2, 0), 1 - h); b = t + h }
            }
            rect = CGRect(x: l, y: t, width: r - l, height: b - t)
        }.onEnded { _ in from = nil }
    }
}
