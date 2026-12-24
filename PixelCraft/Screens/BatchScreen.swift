import PhotosUI
import SwiftUI

/// What happens to every photo in a batch, in this order.
nonisolated struct BatchPlan: Hashable, Sendable {
    enum Back: Hashable, Sendable { case keep, clear, color(RGBA), studio(String) }
    var straighten = false
    var back = Back.color(.white)
    var shadow = true
    var margin = 0.12
    /// Sides the photo cut off lie at the edge of the new picture.
    var pin = true
    var preset = "Square"
    var original = false
    var filter = FilterKind.none
    var auto = false
    var upscale = false
    var png = false
    /// Cutting out is needed for every new background.
    var cuts: Bool { back != .keep }

    /// Makes one finished picture. Runs away from the interface.
    @concurrent func apply(_ input: URL) async throws -> CGImage {
        guard var i = ImageKit.load(url: input, maxPixelSize: 3000) else { throw AppError("This photo can't be read.") }
        if straighten, let s = OnDeviceAI.straighten(i) { i = s }
        if auto, let fixed = RepairSettings(noise: 0.2, sharpness: 0.3, light: 0.8, colour: 0.3, haze: 0).apply(i) { i = fixed }
        if filter != .none { let c = CIImage(cgImage: i); i = ImageKit.ciContext.createCGImage(filter.apply(c, intensity: 1), from: c.extent, format: .RGBA8, colorSpace: ImageKit.sRGB) ?? i }
        let size = original ? ImageKit.size(i) : CanvasPreset.all.first { $0.name == preset }.map { CGSize(width: $0.width, height: $0.height) } ?? ImageKit.size(i)
        if cuts {
            let product = try ProductBuilder.subject(i), fill: Fill = switch back { case .color(let c): .color(c); case .studio(let n): StudioSet.all.first { $0.id == n }.flatMap { $0.draw(size: size, maxSide: 2000) }.flatMap { try? AssetStore.save($0) }.map { .image($0) } ?? .color(.white); default: .transparent }
            let p = try ProductBuilder.project(product, name: "Batch", canvas: size, background: fill, margin: margin, shadow: shadow ? ProductBuilder.floorShadow : ShadowStyle(), pin: pin)
            defer { for a in p.assetIDs { AssetStore.delete(a) } }
            guard let made = await CanvasRenderer.render(p, scale: 1) else { throw AppError("This photo could not be drawn.") }
            i = made
        } else if !original {
            guard let c = ImageKit.context(width: Int(size.width), height: Int(size.height)) else { throw AppError("There isn't enough memory for this size.") }
            // Whole photos fill the shape and lose a little at the edges.
            let k = max(size.width / Double(i.width), size.height / Double(i.height)), w = Double(i.width) * k, h = Double(i.height) * k
            c.interpolationQuality = .high
            c.draw(i, in: CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h))
            i = c.makeImage() ?? i
        }
        if upscale, max(i.width, i.height) <= 4096, let big = OnDeviceAI.upscale(i, factor: 2) { i = big }
        return i
    }
}

@Observable
final class BatchModel {
    struct Item: Identifiable { let id = UUID(); var input: URL; var name: String; var output: URL?; var error: String?; var working = false }
    var items: [Item] = []
    var plan = BatchPlan() { didSet { if plan != oldValue { clear() } } }
    private(set) var running = false
    var done: Int { items.count { $0.output != nil || $0.error != nil } }
    @ObservationIgnored private var work: Task<Void, Never>?
    static let folder: URL = { let u = FileManager.default.temporaryDirectory.appendingPathComponent("batch", isDirectory: true); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }()

    func add(_ picked: [PhotosPickerItem]) async {
        for p in picked {
            guard let d = try? await p.loadTransferable(type: Data.self) else { continue }
            let u = Self.folder.appendingPathComponent(UUID().uuidString)
            if (try? d.write(to: u)) != nil { items.append(Item(input: u, name: "Photo \(items.count + 1)")) }
        }
    }
    func add(_ files: [URL]) {
        for f in files {
            guard f.startAccessingSecurityScopedResource() else { continue }
            defer { f.stopAccessingSecurityScopedResource() }
            let u = Self.folder.appendingPathComponent(UUID().uuidString)
            if (try? FileManager.default.copyItem(at: f, to: u)) != nil { items.append(Item(input: u, name: f.deletingPathExtension().lastPathComponent)) }
        }
    }
    func remove(_ id: UUID) { guard let i = items.firstIndex(where: { $0.id == id }) else { return }; for u in [items[i].input, items[i].output].compactMap(\.self) { try? FileManager.default.removeItem(at: u) }; items.remove(at: i) }
    func removeAll() { stop(); for i in items { remove(i.id) } }
    private func clear() { for i in items.indices { if let o = items[i].output { try? FileManager.default.removeItem(at: o) }; items[i].output = nil; items[i].error = nil } }

    func run(only failed: Bool = false) {
        if failed { for i in items.indices where items[i].error != nil { items[i].error = nil } } else if done == items.count { clear() }
        running = true
        let plan = plan
        work = Task {
            // Two at a time: the graphics chip is shared, and full-size photos are large.
            await withTaskGroup(of: Void.self) { g in for _ in 0..<2 { g.addTask { await self.worker(plan) } } }
            running = false
            if !Task.isCancelled { Haptics.success() }
        }
    }
    private func worker(_ plan: BatchPlan) async {
        while !Task.isCancelled, let i = items.firstIndex(where: { $0.output == nil && $0.error == nil && !$0.working }) {
            let id = items[i].id, input = items[i].input, png = plan.png || plan.back == .clear
            items[i].working = true
            var out: URL?, wrong: String?
            do {
                let made = try await plan.apply(input), u = Self.folder.appendingPathComponent(UUID().uuidString + (png ? ".png" : ".jpg"))
                try await inBackground { guard let d = png ? ImageKit.pngData(made) : ImageKit.jpegData(made) else { throw AppError("The result could not be written.") }; try d.write(to: u) }
                out = u
            } catch { wrong = (error as NSError).code == NSFileWriteOutOfSpaceError ? "There is no space left on this device." : error.localizedDescription }
            if let k = items.firstIndex(where: { $0.id == id }) { items[k].working = false; if !Task.isCancelled { items[k].output = out; items[k].error = wrong } }
        }
    }
    func stop() { work?.cancel(); running = false }
}

struct BatchScreen: View {
    @Environment(AppModel.self) private var app
    @State private var model = BatchModel()
    @State private var picked: [PhotosPickerItem] = []
    @State private var filing = false
    @State private var loading = false
    @State private var naming = 0
    @State private var prefix = AppSettings.shared.filenamePrefix
    @State private var first = 1
    @State private var error: String?
    @State private var sharing: Shared?
    @State private var saved = false
    /// The space that is left, when it may not be enough.
    @State private var tight: String?
    private struct Shared: Identifiable { let id = UUID(); var urls: [URL] }

    var body: some View {
        NavigationStack {
            Group {
                if model.items.isEmpty {
                    VStack(spacing: 16) {
                        PhotosPicker(selection: $picked, maxSelectionCount: 200, selectionBehavior: .ordered, matching: .images) {
                            VStack(spacing: 14) { if loading { ProgressView() } else { Image(systemName: "square.stack.3d.up").font(.system(size: 44, weight: .light)) }; Text(loading ? "Loading photos" : "Choose photos").font(.headline); Text("One look for a whole shop: same backdrop, size and shadow").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center) }.frame(maxWidth: .infinity, minHeight: 240).padding()
                                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [7, 6])).foregroundStyle(.tertiary)).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Button("Choose from Files") { filing = true }
                        Spacer()
                    }.padding()
                } else { working }
            }
            .navigationTitle("Batch")
            .toolbar { if !model.items.isEmpty { ToolbarItem(placement: .topBarLeading) { Button("Clear") { model.removeAll() } }; ToolbarItem(placement: .topBarTrailing) { PhotosPicker(selection: $picked, maxSelectionCount: 200, matching: .images) { Image(systemName: "plus") }.accessibilityLabel("Add photos") } } }
            .onChange(of: picked) { guard !picked.isEmpty else { return }; let p = picked; picked = []; loading = true; Task { await model.add(p); loading = false } }
            .fileImporter(isPresented: $filing, allowedContentTypes: [.image], allowsMultipleSelection: true) { if let f = try? $0.get() { model.add(f) } }
            .sheet(item: $sharing) { ActivitySheet(items: $0.urls).presentationDetents([.medium, .large]) }
            .alert("Batch", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK", role: .cancel) {} } message: { Text(error ?? "") }
            .alert("Little space left", isPresented: Binding(get: { tight != nil }, set: { if !$0 { tight = nil } })) { Button("Go on") { model.run() }; Button("Cancel", role: .cancel) {} } message: { Text("This device has \(tight ?? "") free. Some photos may not be finished.") }
            .onChange(of: model.plan) { saved = false }
        }
    }

    private var working: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                ForEach(model.items) { i in
                    FileThumb(url: i.output ?? i.input).id(i.output).aspectRatio(1, contentMode: .fit).background { if i.output != nil, model.plan.back == .clear { Checkerboard(square: 7) } else { Color(.secondarySystemBackground) } }
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay { if i.working { ZStack { Color.black.opacity(0.35); ProgressView().tint(.white) }.clipShape(RoundedRectangle(cornerRadius: 10)) } }
                        .overlay(alignment: .bottomTrailing) { if i.output != nil { Image(systemName: "checkmark.circle.fill").foregroundStyle(.white, .green).padding(5) } else if i.error != nil { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.white, .orange).padding(5) } }
                        .contextMenu {
                            if let e = i.error { Text(e) }
                            if let o = i.output { Button { Task { if let c = await backgroundValue({ ImageKit.load(url: o, maxPixelSize: 4096) }) { app.openEditor(AppModel.project(with: c, name: i.name)) } } } label: { Label("Edit", systemImage: "slider.horizontal.3") } }
                            Button(role: .destructive) { model.remove(i.id) } label: { Label("Remove", systemImage: "trash") }
                        }
                }
            }.padding()
            VStack(alignment: .leading, spacing: 16) {
                heading("Backdrop")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        choice("Keep", .keep) { Image(systemName: "photo").frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(.secondarySystemBackground)) }
                        choice("None", .clear) { Checkerboard(square: 8) }
                        ForEach([("White", RGBA.white), ("Grey", RGBA.palette[2]), ("Cream", RGBA.palette[13]), ("Black", RGBA.black)], id: \.0) { n, c in choice(n, .color(c)) { c.color } }
                        VStack(spacing: 4) { ColorPicker("Any colour", selection: Binding(get: { if case .color(let c) = model.plan.back { c.color } else { .white } }, set: { model.plan.back = .color(RGBA($0)) })).labelsHidden().frame(width: 60, height: 60); Text("Other").font(.caption2) }
                        ForEach(StudioSet.all) { s in StudioTile(set: s, on: model.plan.back == .studio(s.id)) { model.plan.back = .studio(s.id) }.frame(width: 60) }
                    }.padding(.horizontal).padding(.vertical, 3)
                }
                VStack(spacing: 10) {
                    if model.plan.cuts { Toggle("3D shadow", isOn: $model.plan.shadow); Toggle("Cut-off sides at the edge", isOn: $model.plan.pin); LabeledSlider(title: "Margin", value: $model.plan.margin, range: 0...0.35) }
                    Toggle("Fix the light", isOn: $model.plan.auto)
                    Toggle("Straighten", isOn: $model.plan.straighten)
                    Toggle("Double the size", isOn: $model.plan.upscale)
                    HStack { Text("Size"); Spacer(); Menu(model.plan.original ? "As it is" : model.plan.preset) { Button("As it is") { model.plan.original = true }; ForEach(CanvasPreset.all) { p in Button("\(p.name), \(Int(p.width)) × \(Int(p.height))") { model.plan.original = false; model.plan.preset = p.name } } } }
                    HStack { Text("Filter"); Spacer(); Menu(model.plan.filter.rawValue) { ForEach(FilterKind.allCases) { f in Button(f.rawValue) { model.plan.filter = f } } } }
                    if model.plan.back != .clear { HStack { Text("Format"); Spacer(); Picker("Format", selection: $model.plan.png) { Text("JPG").tag(false); Text("PNG").tag(true) } } }
                }.font(.subheadline).padding(.horizontal)
                heading("File names")
                VStack(spacing: 10) {
                    Picker("Names", selection: $naming) { Text("Name and number").tag(0); Text("Original names").tag(1) }.pickerStyle(.segmented)
                    if naming == 0 { HStack { TextField("Name", text: $prefix).textFieldStyle(.roundedBorder); Stepper("From \(first)", value: $first, in: 0...9999).fixedSize() } }
                }.font(.subheadline).padding(.horizontal)
            }.padding(.bottom, 20)
        }
        .disabled(model.running)
        .safeAreaInset(edge: .bottom) { bar }
    }

    private var bar: some View {
        let failed = model.items.count { $0.error != nil }, finished = model.done == model.items.count
        return VStack(spacing: 8) {
            if model.running { ProgressView(value: Double(model.done), total: Double(model.items.count)) { Text("\(model.done) of \(model.items.count)").font(.footnote.monospacedDigit()) } }
            if failed > 0, !model.running { HStack { Text("\(failed) could not be done").font(.footnote).foregroundStyle(.orange); Spacer(); Button("Try again") { model.run(only: true) }.font(.footnote) } }
            HStack(spacing: 10) {
                if model.running { Button { model.stop() } label: { Text("Stop").frame(maxWidth: .infinity) }.buttonStyle(.bordered) } else if finished {
                    Button { save() } label: { Label(saved ? "Saved" : "Save all", systemImage: saved ? "checkmark" : "arrow.down.to.line").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                    Button { sharing = Shared(urls: named()) } label: { Label("Share", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                } else { Button { start() } label: { Label("Edit \(model.items.count) photos", systemImage: "wand.and.stars").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent) }
            }.controlSize(.large)
        }.padding().background(.bar)
    }

    /// Room for the results, about 8 MB each and twice that at double size, and half a gigabyte for everything else.
    private func start() {
        let free = (try? URL.documentsDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? .max
        let need = Int64(model.items.count) * (model.plan.upscale || model.plan.png ? 24_000_000 : 8_000_000) + 500_000_000
        if free < need { tight = ByteCountFormatter.string(fromByteCount: free, countStyle: .file) } else { model.run() }
    }
    private func heading(_ t: String) -> some View { Text(t).font(.headline).padding(.horizontal) }
    private func choice<V: View>(_ name: String, _ b: BatchPlan.Back, @ViewBuilder _ v: () -> V) -> some View {
        let on = model.plan.back == b
        return Button { model.plan.back = b } label: { VStack(spacing: 4) { v().frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(on ? Color.accentColor : .gray.opacity(0.25), lineWidth: on ? 2.5 : 0.8) }; Text(name).font(.caption2) } }.buttonStyle(.plain)
    }
    private func named() -> [URL] {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("export-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var used = Set<String>()
        return model.items.filter { $0.output != nil }.enumerated().compactMap { n, i in
            guard let o = i.output else { return nil }
            var name = naming == 0 ? "\(prefix.isEmpty ? "Photo" : prefix) \(first + n)" : i.name
            while !used.insert(name).inserted { name += " copy" }
            let u = dir.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-") + "." + o.pathExtension)
            return (try? FileManager.default.copyItem(at: o, to: u)) == nil ? nil : u
        }
    }
    private func save() { Task { do { for u in model.items.compactMap(\.output) { try await MediaIO.saveImageData(Data(contentsOf: u)) }; saved = true; Haptics.success() } catch { self.error = error.localizedDescription } } }
}
