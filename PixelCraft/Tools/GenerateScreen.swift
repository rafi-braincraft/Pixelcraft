import ImagePlayground
import SwiftUI

/// What a hosted image tool asks for, and the instructions it sends with it.
nonisolated struct GenerateKit: Sendable {
    /// Picture slots; the first `needed` have to be filled.
    var slots: [String] = []
    var needed = 1
    var presets: [(name: String, words: String)] = []
    /// What the presets are called above the chips.
    var presetTitle = "Scene"
    var second: [(name: String, words: String)] = []
    var secondTitle = ""
    var placeholder = "Anything else? (optional)"
    /// The tool can't run on presets alone.
    var needsWords = false
    var showsPeople: Bool { slots.contains { $0.hasPrefix("Person") || $0 == "Selfie" } }
    var aspects = true
    /// `$1` is the preset, `$2` the second choice and `$3` the typed words.
    var recipe = "$3"

    static func of(_ tool: ToolID) -> GenerateKit {
        switch tool {
        case .productPhoto:
            GenerateKit(slots: ["Product", "Another angle"],
                        presets: [("Clean studio", "on a seamless light grey studio backdrop with soft wrap-around light"), ("Bold colour", "on a saturated single-colour backdrop that complements the product, with a crisp shadow"),
                                  ("Stone", "on a rough natural stone block with side light"), ("Splash", "with a frozen splash of clear water around it, high-speed photography"), ("Kitchen", "on a bright kitchen worktop, shallow depth of field"),
                                  ("Bathroom", "on a wet marble bathroom shelf with soft daylight"), ("Outdoors", "outdoors on a mossy rock in dappled morning light"), ("Dark and moody", "against a near-black backdrop with a single rim light"), ("Flat lay", "as a neat flat lay seen from directly above, with a few fitting props")],
                        second: [("Eye level", "at eye level"), ("From above", "from a high three-quarter angle"), ("Close-up", "as a tight close-up that shows the material"), ("In use", "being used by a pair of hands")], secondTitle: "Angle",
                        recipe: "Create a professional product photograph of the exact product in the first image, $1, shot $2. Keep the product's shape, colours, label text and proportions identical. Realistic contact shadow, sharp focus, commercial quality. $3")
        case .showcase:
            GenerateKit(slots: ["Product", "Person (optional)"],
                        presets: [("Held", "held naturally in the person's hands toward the camera"), ("Worn", "worn by the person the way it is meant to be worn"), ("At home", "used by the person in a lived-in, sunny home"), ("Street", "with the person on a city street in soft afternoon light"),
                                  ("Office", "with the person at a tidy desk"), ("Gym", "with the person in a bright gym"), ("Café", "with the person at a café table"), ("Nature", "with the person on a walk in nature")],
                        second: [("Woman", "a woman in her thirties"), ("Man", "a man in his thirties"), ("Older woman", "a woman in her sixties"), ("Older man", "a man in his sixties"), ("Hands only", "only the person's hands and forearms")], secondTitle: "Model",
                        recipe: "Create a realistic lifestyle advertisement photo showing the exact product from the first image $1. The model is $2; if a second image is given, use that person instead and keep their face and body the same. Keep the product's design, colours and text identical and at its real size. Modest everyday clothing. $3")
        case .tryOn:
            GenerateKit(slots: ["Garment", "Person"], needed: 1,
                        presets: [("Full body", "a full-length shot, head to shoes"), ("Three-quarter", "a shot from the head to the knees"), ("Half body", "a waist-up shot"), ("Same pose", "the same pose and framing as the photo of the person")], presetTitle: "Framing",
                        second: [("Woman", "a woman with an average build"), ("Man", "a man with an average build"), ("Plus-size woman", "a plus-size woman"), ("Plus-size man", "a plus-size man")], secondTitle: "Model, if you add no person",
                        recipe: "Show the exact garment from the first image worn by a person, as $1. If a second image is given, use that adult person and keep their face, hair, body and background the same; otherwise the model is $2, an adult in a plain studio. Keep the garment's cut, colour, pattern, buttons and logos identical, with natural folds and fit. Everything else the person wears is simple everyday clothing. $3")
        case .ghostMannequin:
            GenerateKit(slots: ["Clothing", "Back or inside (optional)"],
                        presets: [("White", "pure white"), ("Light grey", "light grey"), ("Beige", "warm beige")], presetTitle: "Backdrop",
                        recipe: "Turn the clothing in the first image into a ghost mannequin product photo: the garment keeps a natural three-dimensional worn shape, but no person, mannequin, hanger or stand is visible, and the inside of the collar shows where it should. If a second image is given, use it for the inside. Centre it on a $1 background with a soft shadow. Keep the colour, fabric, stitching and labels identical. $3")
        case .changeProduct:
            GenerateKit(slots: ["Scene", "New product"], needed: 2, placeholder: "Which thing should be swapped? (optional)", aspects: false,
                        recipe: "Replace the main product in the first image with the exact product from the second image. Keep the scene, camera angle, light, hands and background the same. Match the new product's size, perspective and shadow to the scene and keep its design, colours and text identical. $3")
        case .aiMockups:
            GenerateKit(slots: ["Logo or artwork"],
                        presets: [("T-shirt", "printed on the chest of a folded cotton T-shirt"), ("Mug", "printed on a ceramic mug on a desk"), ("Tote bag", "printed on a canvas tote bag hanging on a hook"), ("Business card", "on a stack of business cards"), ("Shopfront", "on a shopfront sign at street level"),
                                  ("Box", "on a cardboard shipping box"), ("Bottle", "on the label of a glass bottle"), ("Phone case", "on the back of a phone case"), ("Poster", "as a framed poster in a bright room"), ("Notebook", "embossed on a notebook cover"), ("Cap", "embroidered on a baseball cap"), ("Billboard", "on a roadside billboard")], presetTitle: "Put it on",
                        recipe: "Create a photorealistic mockup of the artwork in the first image $1. Keep the artwork's shapes, colours and lettering identical, following the surface's curves, texture and light. No other brands or logos in the picture. $3")
        case .aiEdit:
            GenerateKit(slots: ["Photo", "Extra 1", "Extra 2", "Extra 3"], presets: [("Remove the clutter", "remove the clutter in the background"), ("Golden hour", "change the light to golden hour"), ("Make it winter", "make it winter with fresh snow"), ("Night", "make it night with warm lamps"), ("Tidy up", "clean marks, dust and wrinkles"), ("Pencil sketch", "turn it into a detailed pencil sketch")],
                        presetTitle: "Ideas", placeholder: "Say what should change", aspects: false, recipe: "Edit the first image: $1 $3. Use the other images only as references. Keep everything that isn't mentioned the same.")
        case .blend:
            GenerateKit(slots: ["Photo 1", "Photo 2", "Photo 3", "Photo 4"], needed: 2,
                        presets: [("One scene", "Place the subjects of all the images together in one believable scene with the same light, perspective and scale."), ("Double exposure", "Blend the images into an artistic double exposure, one inside the outline of the other."), ("Style of the second", "Redraw the first image with the colours, light and texture of the second image."), ("Seamless collage", "Merge the images into one collage whose edges melt into each other.")], presetTitle: "How",
                        recipe: "$1 Keep every subject recognisable. $3")
        case .aiImages:
            GenerateKit(needed: 0, placeholder: "Describe the picture", needsWords: true, recipe: "$3")
        case .aiLogos:
            GenerateKit(needed: 0, presets: [("Minimal mark", "a minimal geometric symbol with one or two flat colours"), ("Wordmark", "a clean wordmark with one clever detail in a letter"), ("Badge", "a round vintage badge"), ("Monogram", "a monogram of the initials"), ("Mascot", "a friendly simple mascot"), ("Line art", "single-weight line art"), ("Hand-drawn", "a hand-drawn brush mark")], presetTitle: "Style",
                        placeholder: "Brand name and what it does", needsWords: true, aspects: false, recipe: "Logo for this brand: $3. Style: $1. Centred on a plain white background, flat, balanced, readable when small, no mockup, no extra text.")
        default:
            GenerateKit(slots: ["Selfie"],
                        presets: [("Business", "a business portrait with a jacket against a softly blurred office"), ("Studio", "a studio portrait on a plain light grey background"), ("Warm", "an outdoor portrait in late afternoon sun"), ("Black and white", "a classic black and white studio portrait"), ("Colour pop", "a cheerful portrait on a bright single-colour background"), ("Café", "a relaxed portrait at a café window")], presetTitle: "Look",
                        recipe: "Make a professional head-and-shoulders profile picture of the person in the image as $1. Keep the person's face, age, skin, hair and expression exactly the same, do not beautify or reshape anything. Simple everyday clothing. $3")
        }
    }

    func prompt(_ a: Int?, _ b: Int?, _ words: String) -> String {
        recipe.replacingOccurrences(of: "$1", with: a.map { presets[$0].words } ?? presets.first?.words ?? "").replacingOccurrences(of: "$2", with: b.map { second[$0].words } ?? second.first?.words ?? "")
            .replacingOccurrences(of: "$3", with: words.trimmingCharacters(in: .whitespacesAndNewlines)).trimmingCharacters(in: .whitespaces)
    }
}

/// All tools that send pictures or words to a hosted image model. Every result stays in a row, so going back is one tap.
struct GenerateScreen: View {
    let tool: ToolID
    @Environment(\.handoff) private var handoff
    @State private var pictures: [Int: CGImage] = [:]
    @State private var preset: Int?
    @State private var second: Int?
    @State private var words = ""
    @State private var aspect = "1:1"
    @State private var count = 1
    @State private var engine = EditEngine.gemini
    @State private var style = ImageStyle.photo
    @State private var onDevice = !AppSettings.shared.hasCloudKey
    @State private var made: [CGImage] = []
    @State private var shown: Int?
    @State private var busy: String?
    @State private var error: String?
    @State private var work: Task<Void, Never>?

    private var kit: GenerateKit { .of(tool) }
    private var isImages: Bool { tool == .aiImages }
    private var locked: Bool { !AppSettings.shared.hasCloudKey && !isImages }
    private var ready: Bool {
        if (0..<kit.needed).contains(where: { pictures[$0] == nil }) { return false }
        let typed = !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return kit.needsWords ? typed : tool == .aiEdit ? typed || preset != nil : true
    }

    var body: some View {
        ToolScreen(tool: tool, busy: nil, error: $error) {
            if locked { ScrollView { about; CloudKeyCard() } } else {
                VStack(spacing: 0) {
                    stage.frame(maxWidth: .infinity, maxHeight: .infinity).overlay { if let busy { ZStack { BusyOverlay(label: busy); VStack { Spacer(); Button("Cancel") { work?.cancel() }.buttonStyle(.borderedProminent).padding(.bottom, 24) } } } }
                    controls
                }
            }
        }
        .onAppear {
            guard pictures.isEmpty else { return }
            if let h = handoff, !kit.slots.isEmpty { pictures[0] = h.image }
            for (n, i) in Check.photos.prefix(kit.slots.count).enumerated() { pictures[n] = i }
        }
        .onDisappear { work?.cancel() }
    }

    private var about: some View {
        VStack(spacing: 10) { Image(systemName: tool.symbol).font(.system(size: 44, weight: .light)).foregroundStyle(tool.color); Text(tool.subtitle).font(.headline).multilineTextAlignment(.center) }.padding(.top, 40).padding(.horizontal)
    }

    @ViewBuilder private var stage: some View {
        if let shown, made.indices.contains(shown) {
            VStack(spacing: 10) {
                ImagePreview(image: made[shown])
                if made.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(made.indices, id: \.self) { n in
                                Button { self.shown = n } label: { Image(decorative: made[n], scale: 1).resizable().scaledToFill().frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 10)).overlay { if n == shown { RoundedRectangle(cornerRadius: 10).stroke(Color.accentColor, lineWidth: 2.5) } } }.buttonStyle(.plain)
                            }
                        }.padding(3)
                    }.frame(height: 60)
                }
                ResultActions(image: made[shown], tool: tool, prompt: words)
            }.padding()
        } else {
            ScrollView {
                VStack(spacing: 18) {
                    about
                    if !kit.slots.isEmpty {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(kit.slots.indices, id: \.self) { n in ImageSlot(title: kit.slots[n], image: pictures[n], onPick: { pictures[n] = $0 }, onClear: { pictures[n] = nil }) }
                        }.frame(maxWidth: .infinity).padding(.horizontal)
                    }
                    if kit.showsPeople { Text("Only use photos of adults who agreed to it. The pictures are sent to fal.ai.").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 32) }
                }
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            if shown != nil, !kit.slots.isEmpty {
                HStack {
                    Button { shown = nil } label: { Label("Pictures", systemImage: "photo.on.rectangle") }
                    if tool == .aiEdit, let n = shown { Button { pictures = [0: made[n]]; words = ""; preset = nil; shown = nil } label: { Label("Keep editing this", systemImage: "arrow.turn.down.right") } }
                }.font(.subheadline).padding(.horizontal)
            }
            if isImages {
                HStack {
                    if AppSettings.shared.hasCloudKey { Picker("Made by", selection: $onDevice) { Text("Cloud").tag(false); Text("This device").tag(true) }.pickerStyle(.segmented) }
                    if !onDevice { Menu { Picker("Kind", selection: $style) { ForEach(ImageStyle.allCases) { Text($0.rawValue).tag($0) } } } label: { Label(style.rawValue, systemImage: "square.stack") } }
                }.padding(.horizontal)
                if onDevice { Text("Image Playground draws illustrations on this device." + (AppSettings.shared.hasCloudKey ? "" : " Add a fal.ai key in Settings for photos, logos and posters.")).font(.caption).foregroundStyle(.secondary).padding(.horizontal) }
            }
            if !kit.presets.isEmpty { chips(kit.presetTitle, kit.presets.map(\.name), $preset) }
            if !kit.second.isEmpty { chips(kit.secondTitle, kit.second.map(\.name), $second) }
            if !onDevice || !isImages {
                HStack(spacing: 10) {
                    if kit.aspects { menu(aspect, "aspectratio") { Picker("Shape", selection: $aspect) { ForEach(["1:1", "4:5", "3:4", "9:16", "4:3", "16:9"], id: \.self) { Text($0).tag($0) } } } }
                    menu("\(count)", "square.on.square") { Picker("How many", selection: $count) { ForEach(1...4, id: \.self) { Text("\($0)").tag($0) } } }
                    if !kit.slots.isEmpty { menu(engine.rawValue, "cpu") { Picker("Model", selection: $engine) { ForEach(EditEngine.allCases) { Text($0.rawValue).tag($0) } } } }
                    if kit.needsWords, Writer.isAvailable { Button { improve() } label: { Label("Add detail", systemImage: "wand.and.stars") }.font(.footnote).disabled(words.isEmpty) }
                }.padding(.horizontal)
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField(kit.placeholder, text: $words, axis: .vertical).lineLimit(1...4).padding(.horizontal, 14).padding(.vertical, 10).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                Button { run() } label: { Text(made.isEmpty ? "Create" : "Again").fontWeight(.semibold).padding(.horizontal, 6).frame(height: 28) }.buttonStyle(.borderedProminent).disabled(!ready || busy != nil)
            }.padding(.horizontal)
        }
        .padding(.vertical, 12).background(.bar)
    }

    private func chips(_ title: String, _ names: [String], _ pick: Binding<Int?>) -> some View {
        VStack(alignment: .leading, spacing: 6) { Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.horizontal); ChipRow(items: Array(names.indices), title: { names[$0] }, selection: pick) }
    }
    private func menu<V: View>(_ title: String, _ symbol: String, @ViewBuilder _ v: () -> V) -> some View {
        Menu(content: v) { Label(title, systemImage: symbol).font(.footnote.weight(.medium)).padding(.horizontal, 10).frame(height: 32).background(Color(.secondarySystemBackground), in: Capsule()) }
    }

    private func improve() { Task { words = await Writer.enhance(imagePrompt: words) } }

    private func run() {
        let kit = kit, prompt = kit.prompt(preset, second, words), images = kit.slots.indices.compactMap { pictures[$0] }, device = isImages && onDevice, n = count, e = engine, s = tool == .aiLogos ? ImageStyle.logo : style, a = kit.aspects ? aspect : nil
        busy = device ? "Drawing on this device" : "Creating. This can take a minute"
        work = Task {
            defer { busy = nil }
            do {
                let new: [CGImage] = if device { try await PlaygroundImages.generate(prompt, count: n) }
                    else if images.isEmpty { try await CloudAI.current().generate(prompt, style: s, aspect: a ?? "1:1", count: n) }
                    else { try await CloudAI.current().edit(images, prompt: prompt, engine: e, count: n, aspect: a) }
                made = new + made
                shown = 0
                Haptics.success()
            } catch is CancellationError {} catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
}
