import PhotosUI
import SwiftUI

/// The open panel: its title, a way to close it, and its controls.
struct PanelHost: View {
    let model: EditorModel
    let panel: EditorPanel
    let pickBackground: () -> Void, pickPhoto: () -> Void, editText: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(panel.title).font(.subheadline.weight(.semibold))
                Spacer()
                Button(action: close) { Image(systemName: "chevron.down").font(.footnote.weight(.bold)).frame(width: 36, height: 32).contentShape(Rectangle()) }.accessibilityLabel("Close panel")
            }
            .padding(.leading, 16).padding(.trailing, 8).frame(height: 38)
            content.frame(height: height)
        }
        .background(Color(.systemBackground), in: UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20, style: .continuous))
        .id(panel)
    }

    /// Short panels leave more room for the picture.
    private var height: Double {
        switch panel {
        case .opacity: 64
        case .corners: model.selected?.isImage != true ? 64 : model.selected?.frameShape == nil ? 118 : 72
        case .blend: 60
        case .border, .blur, .qr: 150
        case .reflection, .outline, .filter: 176
        case .shadow: model.selected?.shadow.mode == .soft3D ? 290 : 236
        case .layers, .add, .background, .font, .arrange: 270
        default: 226
        }
    }

    @ViewBuilder private var content: some View {
        switch panel {
        case .add: AddPanel(model: model, pickPhoto: pickPhoto)
        case .background: BackgroundPanel(model: model, pickPhoto: pickBackground)
        case .resize: ResizePanel(model: model)
        case .layers: LayersPanel(model: model)
        case .textStyle: TextStylePanel(model: model, editText: editText)
        case .font: FontPanel(model: model)
        case .color: ColorPanel(model: model)
        case .shape: ShapePanel(model: model)
        case .qr: QRPanel(model: model)
        case .shadow: ShadowPanel(model: model)
        case .filter: FilterPanel(model: model)
        case .animate: AnimatePanel(model: model)
        case .arrange: ArrangePanel(model: model)
        default: SimplePanel(model: model, panel: panel)
        }
    }
}

// MARK: - Parts

/// Colours in a row: the system picker first (it has an eyedropper and hex codes), then brand colours and a palette.
struct SwatchRow: View {
    var title: String? = nil
    let selected: RGBA?
    var clear: (() -> Void)? = nil
    let pick: (RGBA) -> Void

    var body: some View {
        HStack(spacing: 10) {
            if let title { Text(title).font(.subheadline).frame(width: 76, alignment: .leading) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ColorPicker("Any colour", selection: Binding(get: { (selected ?? .white).color }, set: { pick(RGBA($0)) })).labelsHidden().frame(width: 32)
                    if let clear { swatch(nil, on: selected == nil, act: clear) }
                    ForEach(BrandKit.shared.colors + RGBA.palette, id: \.self) { c in swatch(c, on: selected?.hex == c.hex) { pick(c) } }
                }.padding(.vertical, 5).padding(.horizontal, 2)
            }
        }
    }

    private func swatch(_ c: RGBA?, on: Bool, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            ZStack {
                if let c { Circle().fill(c.color) } else { Image(systemName: "circle.slash").font(.title2).foregroundStyle(.secondary) }
                Circle().stroke(.gray.opacity(0.35), lineWidth: 0.8)
            }
            .frame(width: 30, height: 30).overlay { if on { Circle().stroke(Color.accentColor, lineWidth: 2.5).padding(-3) } }
        }
        .buttonStyle(.plain).accessibilityLabel(c?.hex ?? "None").accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct GradientRow: View {
    let selected: GradientFill?
    let pick: (GradientFill) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(GradientFill.presets, id: \.self) { g in
                        Button { pick(g) } label: {
                            GradientView(gradient: g).frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay { if selected?.colors == g.colors { RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.accentColor, lineWidth: 2.5) } }
                        }.buttonStyle(.plain)
                    }
                }.padding(2)
            }
            if let g = selected {
                HStack(spacing: 12) {
                    ForEach(g.colors.indices, id: \.self) { n in
                        ColorPicker("Colour \(n + 1)", selection: Binding(get: { g.colors[n].color }, set: { c in var new = g; new.colors[n] = RGBA(c); pick(new) })).labelsHidden()
                    }
                    Slider(value: Binding(get: { g.angle }, set: { a in var new = g; new.angle = a.rounded(); pick(new) }), in: 0...360)
                    Text("\(Int(g.angle))°").font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 38, alignment: .trailing)
                }
            }
        }
    }
}

struct PanelScroll<V: View>: View {
    @ViewBuilder let content: () -> V
    var body: some View {
        ScrollView(.vertical, showsIndicators: false) { VStack(alignment: .leading, spacing: 12, content: content).padding(.horizontal, 16).padding(.bottom, 14) }
    }
}

private struct ChipButton: View {
    let title: String, on: Bool, act: () -> Void
    var body: some View {
        Button(title, action: act).font(.subheadline.weight(.medium)).padding(.horizontal, 14).frame(height: 36)
            .background(on ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule()).foregroundStyle(on ? .white : .primary).buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct ChipLine<T: Hashable>: View {
    let items: [T], title: (T) -> String, on: (T) -> Bool, act: (T) -> Void
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { ForEach(items, id: \.self) { i in ChipButton(title: title(i), on: on(i)) { act(i) } } }.padding(.horizontal, 16) }
    }
}

// MARK: - Design panels

private struct AddPanel: View {
    let model: EditorModel
    let pickPhoto: () -> Void
    @State private var tab = 0
    @State private var link = ""
    @State private var asking = false
    @State private var cutouts = false
    private static let emoji = "😀😂🥰😎🤩🥳😴🤯😱🔥✨⭐️💥💯❤️🧡💛💚💙💜🖤🤍💖💔👍👏🙌🙏💪👀🎉🎁🎈🎂🍕🍔🍟🍩☕️🍹🍎🍓🍋🥑🌸🌹🌿🌵🌴🌈☀️🌙⚡️❄️🌊🐶🐱🦊🐻🐼🦄🐝🦋🚗✈️🚀🏠🏆⚽️🏀🎮🎧📷💻📱💡💰🛍️🛒🏷️📦✅❌❗️❓➡️⬅️⬆️⬇️".map(String.init)
    private static let icons = ["star.fill", "heart.fill", "tag.fill", "cart.fill", "bag.fill", "gift.fill", "flame.fill", "bolt.fill", "sparkles", "crown.fill", "checkmark.seal.fill", "checkmark.circle.fill", "xmark.circle.fill", "arrow.right", "arrow.down", "arrow.up.right",
                                "hand.point.right.fill", "phone.fill", "envelope.fill", "location.fill", "mappin.and.ellipse", "clock.fill", "calendar", "camera.fill", "play.fill", "speaker.wave.2.fill", "leaf.fill", "drop.fill", "sun.max.fill", "moon.fill", "snowflake", "pawprint.fill",
                                "shippingbox.fill", "truck.box.fill", "creditcard.fill", "percent", "dollarsign.circle.fill", "eurosign.circle.fill", "sterlingsign.circle.fill", "globe", "wifi", "person.fill", "hand.thumbsup.fill", "quote.opening", "scissors", "paintbrush.fill", "wrench.and.screwdriver.fill", "house.fill"]

    var body: some View {
        VStack(spacing: 10) {
            Picker("Kind", selection: $tab) { Text("Items").tag(0); Text("Stickers").tag(1); Text("Icons").tag(2); Text("Library").tag(3) }.pickerStyle(.segmented).padding(.horizontal, 16)
            switch tab {
            case 0:
                PanelScroll {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 10)], spacing: 10) {
                        tile("Photo", "photo", pickPhoto)
                        tile("Text", "textformat") { model.addText() }
                        tile("QR code", "qrcode") { asking = true }
                        ForEach(ShapeSpec.Kind.allCases, id: \.self) { k in Button { model.addShape(k) } label: { face(k.rawValue) { ShapeIcon(kind: k) } }.buttonStyle(.plain) }
                    }
                }
            case 1: grid(Self.emoji) { e in Button { model.addSticker(e) } label: { Text(e).font(.system(size: 34)).frame(width: 50, height: 50) }.buttonStyle(.plain) }
            case 2: grid(Self.icons) { s in Button { model.addSymbol(s) } label: { Image(systemName: s).font(.title2).frame(width: 50, height: 50) }.buttonStyle(.plain).accessibilityLabel(s) }
            default: library
            }
        }
        .alert("QR code", isPresented: $asking) {
            TextField("https://", text: $link).textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
            Button("Add") { if !link.isEmpty { model.addQR(link) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The link or text it opens") }
    }

    private func tile(_ title: String, _ symbol: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { face(title) { Image(systemName: symbol).font(.title3) } }.buttonStyle(.plain)
    }
    private func face<V: View>(_ title: String, @ViewBuilder _ icon: () -> V) -> some View {
        VStack(spacing: 8) { icon().frame(height: 24); Text(title).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8) }
            .frame(maxWidth: .infinity, minHeight: 74).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
    private func grid<V: View>(_ items: [String], @ViewBuilder _ cell: @escaping (String) -> V) -> some View {
        ScrollView { LazyVGrid(columns: [GridItem(.adaptive(minimum: 50), spacing: 6)], spacing: 6) { ForEach(items, id: \.self) { cell($0) } }.padding(.horizontal, 14).padding(.bottom, 12) }
    }
    private var library: some View {
        let all = MediaStore.shared.items.filter { $0.kind == .image }, items = cutouts ? all.filter(\.isCutout) : all, logos = cutouts ? [] : BrandKit.shared.logos
        return ScrollView {
            if all.contains(where: \.isCutout) { HStack(spacing: 8) { ChipButton(title: "Everything", on: !cutouts) { cutouts = false }; ChipButton(title: "My cutouts", on: cutouts) { cutouts = true }; Spacer(minLength: 0) }.padding(.horizontal, 16).padding(.bottom, 4) }
            if logos.isEmpty, items.isEmpty { Text("Pictures made with the tools and logos from your brand kit show up here.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(30) }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], spacing: 8) {
                ForEach(logos, id: \.self) { id in thumb(AssetStore.url(id)) { if let i = AssetStore.load(id) { Task { await model.addImage(i, name: "Logo") } } } }
                ForEach(items) { m in thumb(m.url) { Task { if let i = await backgroundValue({ ImageKit.load(url: m.url, maxPixelSize: 4096) }) { await model.addImage(i) } } } }
            }.padding(.horizontal, 16).padding(.bottom, 12)
        }
    }
    private func thumb(_ url: URL, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { FileThumb(url: url).aspectRatio(1, contentMode: .fit).background(Color(.secondarySystemBackground)).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)) }.buttonStyle(.plain)
    }
}

/// A small picture of an image file, read off the main thread.
struct FileThumb: View {
    let url: URL
    var side = 320
    @State private var image: CGImage?
    private static let cache: NSCache<NSURL, CGImage> = { let c = NSCache<NSURL, CGImage>(); c.countLimit = 200; return c }()
    var body: some View {
        Color.clear.overlay { if let i = image ?? Self.cache.object(forKey: url as NSURL) { Image(decorative: i, scale: 1).resizable().scaledToFit() } }
            .task(id: url) {
                if let hit = Self.cache.object(forKey: url as NSURL) { image = hit; return }
                let u = url, s = side
                image = await backgroundValue { ImageKit.load(url: u, maxPixelSize: s) }
                if let image { Self.cache.setObject(image, forKey: u as NSURL) }
            }
    }
}

private struct BackgroundPanel: View {
    let model: EditorModel
    let pickPhoto: () -> Void
    @State private var tab = 0

    var body: some View {
        let fill = model.project.background
        VStack(spacing: 10) {
            Picker("Kind", selection: $tab) { Text("Colour").tag(0); Text("Gradient").tag(1); Text("Studio").tag(2); Text("Photo").tag(3) }.pickerStyle(.segmented).padding(.horizontal, 16)
            PanelScroll {
                switch tab {
                case 0:
                    let c: RGBA? = if case .color(let c) = fill { c } else { nil }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 10)], spacing: 10) {
                        Button { model.change { $0.background = .transparent } } label: { Checkerboard(square: 7).frame(width: 40, height: 40).clipShape(Circle()).overlay { if fill == .transparent { Circle().stroke(Color.accentColor, lineWidth: 2.5).padding(-3) } } }.buttonStyle(.plain).accessibilityLabel("Transparent")
                        ColorPicker("Any colour", selection: Binding(get: { (c ?? .white).color }, set: { v in model.change("bg") { $0.background = .color(RGBA(v)) } })).labelsHidden()
                        ForEach(BrandKit.shared.colors + RGBA.palette, id: \.self) { p in
                            Button { model.change { $0.background = .color(p) } } label: { Circle().fill(p.color).frame(width: 40, height: 40).overlay { Circle().stroke(c?.hex == p.hex ? Color.accentColor : .gray.opacity(0.3), lineWidth: c?.hex == p.hex ? 2.5 : 0.8).padding(c?.hex == p.hex ? -3 : 0) } }.buttonStyle(.plain).accessibilityLabel(p.hex)
                        }
                    }.padding(.top, 4)
                case 1:
                    let g: GradientFill? = if case .gradient(let g) = fill { g } else { nil }
                    GradientRow(selected: g) { v in model.change("bg") { $0.background = .gradient(v) } }
                case 2:
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                        ForEach(StudioSet.all) { s in StudioTile(set: s) { Task { await use(s) } } }
                    }
                default:
                    HStack(spacing: 10) {
                        Button { pickPhoto() } label: { Label("Choose photo", systemImage: "photo").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                        if case .image = fill { Button { model.change { $0.background = .color(.white) } } label: { Label("Remove", systemImage: "xmark").frame(maxWidth: .infinity) }.buttonStyle(.bordered) }
                    }.controlSize(.large)
                    Text("To put your product in a scene you describe, use New Background on the Home tab.").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .onAppear { switch fill { case .gradient: tab = 1; case .image: tab = 2; default: tab = 0 } }
    }

    private func use(_ s: StudioSet) async {
        let size = model.project.size
        if let id = await backgroundValue({ s.draw(size: size, maxSide: 2400).flatMap { try? AssetStore.save($0) } }) { model.change { $0.background = .image(id) } }
    }
}

struct StudioTile: View {
    let set: StudioSet
    var on = false
    let act: () -> Void
    @State private var image: CGImage?
    var body: some View {
        Button(action: act) {
            VStack(spacing: 4) {
                Color(.secondarySystemBackground).aspectRatio(1, contentMode: .fit).overlay { if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() } }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay { if on { RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.accentColor, lineWidth: 2.5) } }
                Text(set.name).font(.caption2).lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .task(id: set.id) { let s = set; image = await StudioSet.thumbnail(s) }
    }
}

private struct ResizePanel: View {
    let model: EditorModel
    @State private var scaling = true
    @State private var width = ""
    @State private var height = ""
    var body: some View {
        PanelScroll {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(CanvasPreset.all) { p in
                        let on = model.project.width == p.width && model.project.height == p.height, box = fitted(CGSize(width: p.width, height: p.height), in: CGSize(width: 56, height: 56))
                        Button { model.resize(to: CGSize(width: p.width, height: p.height), scaling: scaling) } label: {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 5).fill(on ? Color.accentColor.opacity(0.25) : Color(.secondarySystemBackground)).overlay { RoundedRectangle(cornerRadius: 5).stroke(on ? Color.accentColor : .gray.opacity(0.4)) }
                                    .frame(width: box.width, height: box.height).overlay { Image(systemName: p.symbol).font(.footnote) }
                                Text(p.name).font(.caption2).lineLimit(2).multilineTextAlignment(.center).frame(width: 74, height: 28, alignment: .top)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 8) {
                TextField("Width", text: $width).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                Text("×")
                TextField("Height", text: $height).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                Button("Set") { if let w = Double(width), let h = Double(height), w >= 16, h >= 16 { model.resize(to: CGSize(width: min(w, CanvasPreset.maxSide), height: min(h, CanvasPreset.maxSide)), scaling: scaling); UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } }.buttonStyle(.bordered)
            }
            Toggle("Scale the design to fit", isOn: $scaling).font(.subheadline)
        }
        .onAppear { width = "\(Int(model.project.width))"; height = "\(Int(model.project.height))" }
        .onChange(of: model.project.size) { width = "\(Int(model.project.width))"; height = "\(Int(model.project.height))" }
    }
}

private struct LayersPanel: View {
    let model: EditorModel
    var body: some View {
        List {
            ForEach(model.project.layers.reversed()) { l in
                HStack(spacing: 12) {
                    Group { if let b = model.baked[l.id] { Image(decorative: b.content.image, scale: 1).resizable().scaledToFit() } else { Color.clear } }
                        .frame(width: 40, height: 40).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                    Text(l.text?.text.replacingOccurrences(of: "\n", with: " ") ?? l.name).font(.subheadline).lineLimit(1).foregroundStyle(l.hidden ? .secondary : .primary)
                    Spacer()
                    Button { model.edit(l.id) { $0.locked.toggle() } } label: { Image(systemName: l.locked ? "lock.fill" : "lock.open").frame(width: 34, height: 40) }.accessibilityLabel(l.locked ? "Unlock" : "Lock")
                    Button { model.edit(l.id) { $0.hidden.toggle() } } label: { Image(systemName: l.hidden ? "eye.slash" : "eye").frame(width: 34, height: 40) }.accessibilityLabel(l.hidden ? "Show" : "Hide")
                }
                .buttonStyle(.plain).contentShape(Rectangle()).onTapGesture { model.selection = l.id; model.panel = nil }
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 12))
                .listRowBackground(model.selection == l.id ? Color.accentColor.opacity(0.12) : Color.clear)
            }
            .onMove { from, to in
                model.change { p in
                    var shown = Array(p.layers.reversed())
                    shown.move(fromOffsets: from, toOffset: to)
                    p.layers = shown.reversed()
                }
            }
            .onDelete { set in let shown = Array(model.project.layers.reversed()); for i in set { model.delete(shown[i].id) } }
            if model.project.layers.isEmpty { Text("Nothing here yet. Add a photo, text or a shape.").font(.footnote).foregroundStyle(.secondary) }
        }
        .listStyle(.plain)
    }
}

// MARK: - Text, shapes and codes

private struct TextStylePanel: View {
    let model: EditorModel
    let editText: () -> Void
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                ForEach(TextStyles.all) { s in
                    TextStyleTile(style: s) { model.editText { $0 = s.apply(to: $0) } }
                }
            }.padding(.horizontal, 16).padding(.bottom, 12)
        }
    }
}

struct TextStyleTile: View {
    let style: TextStyle
    let act: () -> Void
    @State private var image: CGImage?
    var body: some View {
        Button(action: act) {
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(white: (style.spec.color.luminance > 0.7 && style.spec.background == nil && style.spec.strokeColor == nil) || style.spec.glow != nil ? 0.16 : 0.9))
                .frame(height: 58).overlay { if let image { Image(decorative: image, scale: 2).resizable().scaledToFit().padding(6) } }
        }
        .buttonStyle(.plain).accessibilityLabel(style.name)
        .task { let s = style; image = await backgroundValue { var t = s.spec; t.text = s.name; t.fontSize = 44; return ContentDrawing.text(t, size: ContentDrawing.measure(t), scale: 1) } }
    }
}

private struct FontPanel: View {
    let model: EditorModel
    @State private var search = ""
    var body: some View {
        if let t = model.selected?.text {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(TextAlign.allCases, id: \.self) { a in small("text.align\(a.rawValue)", a.rawValue, on: t.alignment == a) { model.editText { $0.alignment = a } } }
                    small("textformat", "All capitals", on: t.allCaps) { model.editText { $0.allCaps.toggle() } }
                    TextField("Find a font", text: $search).textFieldStyle(.roundedBorder).autocorrectionDisabled()
                }.padding(.horizontal, 16)
                VStack(spacing: 2) {
                    LabeledSlider(title: "Letters", value: Binding(get: { t.letterSpacing }, set: { v in model.editText("ls") { $0.letterSpacing = v } }), range: -0.1...0.6, onEditingChanged: { if !$0 { model.endStep() } })
                    LabeledSlider(title: "Lines", value: Binding(get: { t.lineSpacing }, set: { v in model.editText("li") { $0.lineSpacing = v } }), range: -0.4...1, onEditingChanged: { if !$0 { model.endStep() } })
                }.padding(.horizontal, 16)
                ScrollViewReader { r in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach((BrandKit.shared.fonts + (TextStyles.fonts + TextStyles.more).filter { !BrandKit.shared.fonts.contains($0) }).filter { search.isEmpty || $0.localizedCaseInsensitiveContains(search) }, id: \.self) { f in
                                Button { model.editText { $0.fontName = f } } label: {
                                    HStack { Text(UIFont(name: f, size: 12)?.familyName ?? f).font(.custom(f, fixedSize: 19)).lineLimit(1); Spacer(); if f == t.fontName { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) } }.frame(height: 38).contentShape(Rectangle())
                                }.buttonStyle(.plain).id(f)
                            }
                        }.padding(.horizontal, 18)
                    }.onAppear { r.scrollTo(t.fontName, anchor: .center) }
                }
            }
        }
    }
    private func small(_ symbol: String, _ label: String, on: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: symbol).frame(width: 36, height: 34).background(on ? Color.accentColor : Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 9)).foregroundStyle(on ? .white : .primary) }.buttonStyle(.plain).accessibilityLabel(label)
    }
}

private struct ColorPanel: View {
    let model: EditorModel
    @State private var tab = 0
    var body: some View {
        switch model.selected?.content {
        case .text(let t):
            VStack(spacing: 10) {
                Picker("Part", selection: $tab) { Text("Words").tag(0); Text("Blend").tag(1); Text("Edge").tag(2); Text("Glow").tag(3); Text("Label").tag(4) }.pickerStyle(.segmented).padding(.horizontal, 16)
                PanelScroll {
                    switch tab {
                    case 0: SwatchRow(selected: t.gradient == nil ? t.color : nil) { c in model.editText("tc") { $0.color = c; $0.gradient = nil } }
                    case 1:
                        GradientRow(selected: t.gradient) { g in model.editText("tg") { $0.gradient = g } }
                        if t.gradient != nil { Button("Use one colour") { model.editText { $0.gradient = nil } }.buttonStyle(.bordered) }
                    case 2:
                        SwatchRow(selected: t.strokeColor, clear: { model.editText { $0.strokeColor = nil } }) { c in model.editText("sc") { $0.strokeColor = c } }
                        if t.strokeColor != nil { LabeledSlider(title: "Thickness", value: Binding(get: { t.strokeWidth }, set: { v in model.editText("sw") { $0.strokeWidth = v } }), range: 0.01...0.3, onEditingChanged: { if !$0 { model.endStep() } }) }
                    case 3: SwatchRow(selected: t.glow, clear: { model.editText { $0.glow = nil } }) { c in model.editText("gl") { $0.glow = c } }
                    default: SwatchRow(selected: t.background, clear: { model.editText { $0.background = nil } }) { c in model.editText("bgc") { $0.background = c } }
                    }
                }
            }
        case .shape(let s):
            PanelScroll {
                let c: RGBA? = if case .color(let c) = s.fill { c } else { nil }, g: GradientFill? = if case .gradient(let g) = s.fill { g } else { nil }
                SwatchRow(selected: c) { v in set(s, .color(v)) }
                GradientRow(selected: g) { v in set(s, .gradient(v)) }
            }
        case .symbol(let n, let c): PanelScroll { SwatchRow(selected: c) { v in model.edit("yc") { $0.content = .symbol(n, v) } } }
        case .qr(let t, let c): PanelScroll { SwatchRow(selected: c) { v in model.edit("qc") { $0.content = .qr(t, v) } }; Text("Dark colours scan best.").font(.footnote).foregroundStyle(.secondary) }
        default: EmptyView()
        }
    }
    private func set(_ s: ShapeSpec, _ f: Fill) { model.edit("sf") { var n = s; n.fill = f; $0.content = .shape(n) } }
}

/// A shape as it will look on the canvas.
private struct ShapeIcon: View {
    let kind: ShapeSpec.Kind
    var side = 24.0
    var body: some View {
        var s = ShapeSpec.plain(kind)
        // Fewer pieces than on the canvas, or they would be too small to see.
        if [.stripes, .dots, .checks, .confetti].contains(kind) { s.points = 4 }
        return Path(ContentDrawing.path(s, in: CGRect(x: 0, y: 0, width: side, height: side)).cgPath)
            .fill(style: FillStyle(eoFill: kind == .ring)).frame(width: side, height: side)
    }
}

/// Shapes in one line, to choose one.
private struct ShapeLine: View {
    let items: [ShapeSpec.Kind], on: ShapeSpec.Kind?
    /// Shown first when there may be none.
    var none: String?
    let act: (ShapeSpec.Kind?) -> Void
    var body: some View {
        ScrollViewReader { r in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if let none { cell(on == nil, none) { act(nil) } icon: { Image(systemName: "slash.circle").font(.title3) } }
                    ForEach(items, id: \.self) { k in cell(on == k, k.rawValue) { act(k) } icon: { ShapeIcon(kind: k) }.id(k) }
                }.padding(.horizontal, 16)
            }.onAppear { if let on { r.scrollTo(on, anchor: .center) } }
        }
    }
    private func cell<V: View>(_ chosen: Bool, _ name: String, _ act: @escaping () -> Void, @ViewBuilder icon: () -> V) -> some View {
        Button(action: act) { icon().frame(width: 48, height: 44).background(chosen ? Color.accentColor : Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous)).foregroundStyle(chosen ? .white : .primary) }
            .buttonStyle(.plain).accessibilityLabel(name).accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

private struct ShapePanel: View {
    let model: EditorModel
    var body: some View {
        if case .shape(let s) = model.selected?.content {
            VStack(alignment: .leading, spacing: 12) {
                ShapeLine(items: ShapeSpec.Kind.allCases, on: s.kind) { k in if let k { set { $0.kind = k } } }
                Group {
                    if s.kind.countsPoints { LabeledSlider(title: "Points", value: Binding(get: { Double(s.points) }, set: { v in set("pt") { $0.points = Int(v.rounded()) } }), range: 3...16, format: { "\(Int($0))" }, onEditingChanged: { if !$0 { model.endStep() } }) }
                    if s.kind.hasAmount {
                        LabeledSlider(title: s.kind == .blob ? "Wobble" : s.kind == .dots ? "Size" : s.kind == .ring ? "Width" : "Depth", value: Binding(get: { s.randomness }, set: { v in set("rn") { $0.randomness = v } }), range: 0...0.8, onEditingChanged: { if !$0 { model.endStep() } })
                    }
                    if s.kind == .blob || s.kind == .confetti {
                        Button { set { $0.seed = Int.random(in: 1...9999) } } label: { Label("Another one", systemImage: "shuffle") }.buttonStyle(.bordered)
                    }
                    Text("Drag the bars on the right and bottom edge to stretch it.").font(.footnote).foregroundStyle(.secondary)
                }.padding(.horizontal, 16)
                Spacer(minLength: 0)
            }
        }
    }
    private func set(_ key: String? = nil, _ f: @escaping (inout ShapeSpec) -> Void) { model.edit(key) { l in if case .shape(var s) = l.content { f(&s); l.content = .shape(s); l.name = s.kind.rawValue } } }
}

private struct QRPanel: View {
    let model: EditorModel
    @State private var text = ""
    var body: some View {
        PanelScroll {
            TextField("Link or text", text: $text).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL).textFieldStyle(.roundedBorder)
                .onChange(of: text) { if !text.isEmpty { model.edit("qr") { if case .qr(_, let c) = $0.content { $0.content = .qr(text, c) } } } }
            Text("The code changes while you type.").font(.footnote).foregroundStyle(.secondary)
        }.onAppear { if case .qr(let t, _) = model.selected?.content { text = t } }
    }
}

// MARK: - Look panels

struct ShadowPanel: View {
    let model: EditorModel
    @State private var more = false
    var body: some View {
        if let l = model.selected {
            VStack(spacing: 10) {
                Picker("Shadow", selection: Binding(get: { l.shadow.mode }, set: { m in model.edit { $0.shadow.mode = m } })) {
                    ForEach([ShadowStyle.Mode.none, .soft3D, .drop], id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).padding(.horizontal, 16)
                switch l.shadow.mode {
                case .none: Text("3D casts a real shadow on the floor from a light you place. Drop is a flat shadow behind the layer.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 24); Spacer()
                case .soft3D: LightControls(style: l.shadow, busy: model.casting.contains(l.id)) { ended, f in model.adjustShadow(ended: ended, f) }
                case .drop:
                    PanelScroll {
                        slider("Strength", \.opacity, 0...1, l)
                        slider("Blur", \.blur, 0...0.2, l)
                        slider("Sideways", \.offsetX, -0.3...0.3, l)
                        slider("Down", \.offsetY, -0.3...0.3, l)
                        SwatchRow(title: "Colour", selected: l.shadow.color) { c in model.edit("shc") { $0.shadow.color = c } }
                    }
                }
            }
        }
    }
    private func slider(_ t: String, _ k: WritableKeyPath<ShadowStyle, Double>, _ r: ClosedRange<Double>, _ l: Layer) -> some View {
        LabeledSlider(title: t, value: Binding(get: { l.shadow[keyPath: k] }, set: { v in model.edit(t) { $0.shadow[keyPath: k] = v } }), range: r, onEditingChanged: { if !$0 { model.endStep() } })
    }
}

private struct FilterPanel: View {
    let model: EditorModel
    @State private var base: CGImage?
    var body: some View {
        if let l = model.selected {
            VStack(spacing: 10) {
                FilterRow(base: base, selected: l.filter) { f in model.edit { $0.filter = f } }
                LabeledSlider(title: "Strength", value: Binding(get: { l.filterIntensity }, set: { v in model.edit("fi") { $0.filterIntensity = v } }), range: 0...1, onEditingChanged: { if !$0 { model.endStep() } })
                    .padding(.horizontal, 16).disabled(l.filter == .none)
            }
            .task(id: l.imageAsset) { if let i = await model.source(l.id) { base = await backgroundValue { ImageKit.downscaled(i, maxSide: 200) } } }
        }
    }
}

struct FilterRow: View {
    let base: CGImage?
    let selected: FilterKind
    let pick: (FilterKind) -> Void
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) { ForEach(FilterKind.allCases) { f in FilterTile(base: base, filter: f, on: f == selected) { pick(f) } } }.padding(.horizontal, 16)
        }.frame(height: 100)
    }
}

private struct FilterTile: View {
    let base: CGImage?, filter: FilterKind, on: Bool, act: () -> Void
    @State private var image: CGImage?
    var body: some View {
        Button(action: act) {
            VStack(spacing: 4) {
                Color(.secondarySystemBackground).frame(width: 72, height: 76).overlay { if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() } }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).overlay { if on { RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.accentColor, lineWidth: 2.5) } }
                Text(filter.rawValue).font(.caption2).lineLimit(1).frame(width: 72)
            }
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
        .task(id: base.map { ObjectIdentifier($0) }) {
            guard let base else { return }
            let f = filter
            image = await backgroundValue { let i = CIImage(cgImage: base); return ImageKit.ciContext.createCGImage(f.apply(i, intensity: 1), from: i.extent) }
        }
    }
}

/// Panels that are a few sliders and a colour.
private struct SimplePanel: View {
    let model: EditorModel
    let panel: EditorPanel
    var body: some View {
        if let l = model.selected {
            switch panel {
            case .adjust:
                PanelScroll {
                    row(l, "Brightness", \.adjust.brightness, -1...1); row(l, "Contrast", \.adjust.contrast, -1...1); row(l, "Saturation", \.adjust.saturation, -1...1)
                    row(l, "Vibrance", \.adjust.vibrance, -1...1); row(l, "Warmth", \.adjust.temperature, -1...1); row(l, "Tint", \.adjust.tint, -1...1)
                    Button("Reset") { model.edit { $0.adjust = Adjustments() } }.buttonStyle(.bordered).disabled(l.adjust.isIdentity)
                }
            case .outline:
                PanelScroll {
                    HStack(spacing: 8) {
                        ChipButton(title: "None", on: !l.outline.enabled) { model.edit { $0.outline.enabled = false } }
                        ForEach(OutlineLook.all) { o in ChipButton(title: o.name, on: l.outline.enabled && l.outline.color == o.color) { model.edit { $0.outline.enabled = true; $0.outline.color = o.color; $0.outline.width = o.width; $0.outline.smoothness = o.smooth } } }
                    }
                    if l.outline.enabled {
                        row(l, "Thickness", \.outline.width, 0.004...0.12); row(l, "Roundness", \.outline.smoothness, 0...1)
                        SwatchRow(title: "Colour", selected: l.outline.color) { c in model.edit("oc") { $0.outline.color = c } }
                    }
                }
            case .corners:
                PanelScroll {
                    if l.isImage { ShapeLine(items: ShapeSpec.Kind.frames, on: l.frameShape, none: "No shape") { k in model.edit { $0.frameShape = k } }.padding(.horizontal, -16) }
                    if l.frameShape == nil { row(l, "Radius", \.cornerRadius, 0...0.5) }
                }
            case .border:
                PanelScroll {
                    Toggle("Border", isOn: Binding(get: { l.border.enabled }, set: { v in model.edit { $0.border.enabled = v } })).font(.subheadline)
                    if l.border.enabled { row(l, "Thickness", \.border.width, 0.004...0.15); SwatchRow(title: "Colour", selected: l.border.color) { c in model.edit("bc") { $0.border.color = c } } }
                }
            case .blur:
                PanelScroll {
                    Picker("Blur", selection: Binding(get: { l.blur.kind }, set: { v in model.edit { $0.blur.kind = v } })) { Text("None").tag(BlurStyle.Kind.none); Text("Soft").tag(BlurStyle.Kind.gaussian); Text("Motion").tag(BlurStyle.Kind.motion) }.pickerStyle(.segmented)
                    if l.blur.kind != .none { row(l, "Amount", \.blur.radius, 0.001...0.1, { String(format: "%.0f", $0 * 1000) }) }
                    if l.blur.kind == .motion { row(l, "Direction", \.blur.angle, 0...180, { "\(Int($0))°" }) }
                }
            case .reflection:
                PanelScroll {
                    Toggle("Reflection", isOn: Binding(get: { l.reflection.enabled }, set: { v in model.edit { $0.reflection.enabled = v } })).font(.subheadline)
                    if l.reflection.enabled { row(l, "Strength", \.reflection.opacity, 0.05...1); row(l, "Length", \.reflection.length, 0.05...1); row(l, "Gap", \.reflection.gap, -0.1...0.3) }
                }
            case .opacity: row(l, "Opacity", \.opacity, 0...1).padding(.horizontal, 16)
            case .blend: ChipLine(items: BlendModeOption.allCases, title: \.title, on: { $0 == l.blend }) { b in model.edit { $0.blend = b } }
            default: EmptyView()
            }
        }
    }
    private func row(_ l: Layer, _ t: String, _ k: WritableKeyPath<Layer, Double>, _ r: ClosedRange<Double>, _ f: @escaping (Double) -> String = { String(format: "%.0f", $0 * 100) }) -> some View {
        LabeledSlider(title: t, value: Binding(get: { l[keyPath: k] }, set: { v in model.edit(t) { $0[keyPath: k] = v } }), range: r, format: f, onEditingChanged: { if !$0 { model.endStep() } })
    }
}

nonisolated struct OutlineLook: Identifiable, Sendable {
    var name: String, color: RGBA, width: Double, smooth: Double
    var id: String { name }
    static let all = [OutlineLook(name: "White", color: .white, width: 0.035, smooth: 0.6), OutlineLook(name: "Blue", color: RGBA(r: 0.16, g: 0.45, b: 1), width: 0.025, smooth: 0.4),
                      OutlineLook(name: "Yellow", color: RGBA(r: 1, g: 0.85, b: 0.15), width: 0.03, smooth: 0.4), OutlineLook(name: "Black", color: .black, width: 0.02, smooth: 0.3)]
}

private struct ArrangePanel: View {
    let model: EditorModel
    var body: some View {
        if let l = model.selected {
            PanelScroll {
                line("Align") {
                    b("align.horizontal.left", "Left") { model.align(.left) }; b("align.horizontal.center", "Middle") { model.align(.middle) }; b("align.horizontal.right", "Right") { model.align(.right) }
                    b("align.vertical.top", "Top") { model.align(.top) }; b("align.vertical.center", "Centre") { model.align(.centre) }; b("align.vertical.bottom", "Bottom") { model.align(.bottom) }
                }
                line("Order") {
                    b("square.3.layers.3d.top.filled", "To front") { model.order(.front) }; b("arrow.up", "Forward") { model.order(.forward) }; b("arrow.down", "Backward") { model.order(.backward) }; b("square.3.layers.3d.bottom.filled", "To back") { model.order(.back) }
                }
                line("Nudge") {
                    b("chevron.left", "Nudge left") { model.nudge(-1, 0) }; b("chevron.right", "Nudge right") { model.nudge(1, 0) }; b("chevron.up", "Nudge up") { model.nudge(0, -1) }; b("chevron.down", "Nudge down") { model.nudge(0, 1) }
                }
                line("Flip") {
                    b("arrow.left.and.right.righttriangle.left.righttriangle.right", "Flip sideways") { model.edit { $0.flipX.toggle() } }; b("arrow.up.and.down.righttriangle.up.righttriangle.down", "Flip upside down") { model.edit { $0.flipY.toggle() } }
                    b(l.locked ? "lock.fill" : "lock.open", l.locked ? "Unlock" : "Lock") { model.edit { $0.locked.toggle() } }
                }
                LabeledSlider(title: "Turn", value: Binding(get: { l.rotation * 180 / .pi }, set: { v in model.edit("rot") { $0.rotation = v * .pi / 180 } }), range: -180...180, format: { "\(Int($0.rounded()))°" }, onEditingChanged: { if !$0 { model.endStep() } })
                if l.isImage { Toggle("Ask for a photo here when used as a template", isOn: Binding(get: { l.replaceable }, set: { v in model.edit { $0.replaceable = v } })).font(.footnote) }
            }
        }
    }
    private func line<V: View>(_ t: String, @ViewBuilder _ v: () -> V) -> some View { HStack(spacing: 8) { Text(t).font(.subheadline).frame(width: 52, alignment: .leading); v() } }
    private func b(_ symbol: String, _ label: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: symbol).frame(maxWidth: 48).frame(height: 38).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10)) }.buttonStyle(.plain).accessibilityLabel(label)
    }
}

private struct AnimatePanel: View {
    let model: EditorModel
    var body: some View {
        if let l = model.selected {
            VStack(alignment: .leading, spacing: 12) {
                ChipLine(items: LayerAnimation.Kind.allCases, title: \.rawValue, on: { $0 == l.animation.kind }) { k in model.edit { $0.animation.kind = k } }
                Group {
                    LabeledSlider(title: "Starts at", value: Binding(get: { l.animation.delay }, set: { v in model.edit("dl") { $0.animation.delay = (v * 10).rounded() / 10 } }), range: 0...5, format: { String(format: "%.1fs", $0) }, onEditingChanged: { if !$0 { model.endStep() } }).disabled(l.animation.kind == .none)
                    HStack(spacing: 8) {
                        Text("Video length").font(.subheadline)
                        Spacer()
                        ForEach([6.0, 10, 15], id: \.self) { s in ChipButton(title: "\(Int(s)) s", on: model.project.animationLength == s) { model.change { $0.animationLength = s } } }
                    }
                    Button { model.play() } label: { Label("Play", systemImage: "play.fill").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).disabled(!model.project.isAnimated)
                }.padding(.horizontal, 16)
                Spacer(minLength: 0)
            }
        }
    }
}
