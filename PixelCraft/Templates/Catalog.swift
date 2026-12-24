import CoreGraphics
import Foundation

/// All the ways to lay out a template, sorted by what they are good for.
nonisolated enum Layouts {
    typealias Draw = @Sendable (inout Board) -> Void
    struct Entry: Sendable {
        let name: String, draw: Draw
        /// The shapes of canvas it works on: post, square, story, wide, pin, flyer, card.
        let formats: String
        init(_ name: String, _ formats: String, _ draw: @escaping Draw) { self.name = name; self.formats = formats; self.draw = draw }
    }

    /// By kind of text: s sale, p product, f photo, l list, e event, i invitation, m menu, h hours, q quote, r review, n news, b before and after, o either or, v vote, c chat, z receipt, k slides, t video picture.
    static let pools: [Character: [Entry]] = [
        "s": sale, "p": product, "f": photos, "l": lists, "e": events, "i": invites, "m": menus, "h": hours, "q": quotes, "r": reviews, "n": news, "b": changes,
        "o": [Entry("Either or", "PSTN", thisOrThat)], "v": [Entry("Vote", "PSTN", poll)], "c": [Entry("Chat", "PSTN", chat)], "z": [Entry("Receipt", "PSTN", receipt)], "k": slides, "t": videos,
    ]
    private static let sale: [Entry] = [
        Entry("Burst", "PSTWN", price), Entry("Coupon", "PSTW", coupon), Entry("Percent", "PSTWN", percent), Entry("Rays", "PSTWN", rays), Entry("Tag", "PTWN", tag), Entry("Halves", "PSTWN", halves), Entry("Big word", "PTN", bigWord), Entry("Photo ticket", "PTWN", ticketPhoto), Entry("Tapes", "PSTWN", tapes), Entry("Stripes", "PSTWN", stripes), Entry("Bento", "PSTWN", bento), Entry("Sticker", "PSTWN", sticker), Entry("Rings", "PSTW", rings), Entry("Two tone", "PTWN", twoTone), Entry("Block", "PSTWN", block),
    ]
    private static let product: [Entry] = [
        Entry("Spotlight", "PSTWN", spot), Entry("Studio", "PSTN", inStudio), Entry("Big word", "PTN", bigWord), Entry("Points", "PTWN", points), Entry("Niche", "PSTN", niche), Entry("Two tone", "PTWN", twoTone), Entry("Rising", "PSTN", rising), Entry("Editorial", "PTN", editorial), Entry("Sticker", "PSTWN", sticker), Entry("Notes", "PSTN", notes), Entry("Halo", "PSTWN", halo), Entry("Line-up", "PSTWN", lineUp), Entry("Bento", "PSTWN", bento), Entry("Stripes", "PSTWN", stripes), Entry("Shelf", "PSTN", shelf), Entry("Rays", "PSTWN", rays),
    ]
    private static let photos: [Entry] = [
        Entry("Full photo", "PSTWN", fullLow), Entry("Arch", "PTN", arch), Entry("Top photo", "PSTN", topPhoto), Entry("Polaroid", "PTWN", polaroid), Entry("Gallery", "PSTWN", gallery), Entry("Circle", "PTWN", circle), Entry("Magazine", "PTN", magazine), Entry("Split", "PSWN", split), Entry("Card", "PSTWN", card), Entry("Strips", "PSTWN", strips), Entry("Dome", "PSTN", dome), Entry("Blob", "PTWN", blob), Entry("Framed", "PSTWN", framed), Entry("Pair", "PSTWN", pair), Entry("Low photo", "PSTN", lowPhoto), Entry("Side bar", "PSTWN", sideBar), Entry("Four", "PSTN", four), Entry("Arches", "PTWN", arches), Entry("Band", "PSTWN", band), Entry("Corner", "PTWN", corner), Entry("Mosaic", "PSTWN", mosaic), Entry("Block", "PSTWN", block), Entry("Booth", "PTN", booth), Entry("Centre", "PSTWN", fullCentre),
    ]
    private static let lists: [Entry] = [Entry("Numbers", "PSTWN", numbered), Entry("Photo list", "PTWN", listPhoto), Entry("Paper list", "PSTWN", checks), Entry("Tiles", "PSTWN", tiles), Entry("Points", "PTWN", points)]
    private static let events: [Entry] = [
        Entry("Date", "PSTWN", date), Entry("Full photo", "PSTWN", fullLow), Entry("Party", "PSTWN", party), Entry("Photo ticket", "PTWN", ticketPhoto), Entry("Calendar", "PSTWN", calendar), Entry("Neon", "PSTWN", neon), Entry("Sunset", "PSTWN", sunset), Entry("Low photo", "PSTN", lowPhoto), Entry("Tapes", "PSTWN", tapes), Entry("Block", "PSTWN", block), Entry("Shapes", "PSTWN", swiss), Entry("Arch", "PTN", arch), Entry("Waves", "PSTWN", waves), Entry("Rings", "PSTW", rings), Entry("Centre", "PSTWN", fullCentre),
    ]
    private static let invites: [Entry] = [Entry("Frame", "CSTP", invitation), Entry("Garland", "CSTP", garland), Entry("Arch", "CTP", arch), Entry("Photo frame", "CSTP", framed), Entry("Centre", "CSTP", fullCentre), Entry("Flowers", "CSTP", flowerType), Entry("Dome", "CSTP", dome), Entry("Polaroid", "CTP", polaroid)]
    private static let menus: [Entry] = [Entry("Menu", "FTPSW", menu), Entry("Photo menu", "FTPSW", menuPhoto)]
    private static let hours: [Entry] = [Entry("Times", "FTPSW", schedule), Entry("Timeline", "FTPSW", timeline)]
    private static let quotes: [Entry] = [Entry("Quote", "PSTWN", quote), Entry("Full photo", "PSTWN", fullLow), Entry("Corners", "PSTWN", quoteBox), Entry("Big type", "PSTN", bigType), Entry("Blobs", "PSTWN", blobs), Entry("Centre", "PSTWN", fullCentre), Entry("Note", "PSTWN", note), Entry("Photo frame", "PSTWN", framed), Entry("Cards", "PSTWN", cards), Entry("Flowers", "PSTWN", flowerType), Entry("Sunset", "PSTN", sunset)]
    private static let reviews: [Entry] = [Entry("Review", "PSTWN", review), Entry("Big words", "PSTWN", reviewBig), Entry("With photo", "PSTWN", reviewPhoto), Entry("Corners", "PSTWN", quoteBox), Entry("Cards", "PSTWN", cards)]
    private static let news: [Entry] = [Entry("Big type", "PSTN", bigType), Entry("Window", "PSTWN", window), Entry("Rings", "PSTW", rings), Entry("Echo", "PSTN", echo), Entry("Waves", "PSTWN", waves), Entry("Cards", "PSTWN", cards), Entry("Party", "PSTWN", party), Entry("Blobs", "PSTWN", blobs), Entry("Tapes", "PSTWN", tapes), Entry("Sticker", "PSTWN", sticker), Entry("Flowers", "PSTWN", flowerType), Entry("Note", "PSTWN", note), Entry("Shapes", "PSTWN", swiss), Entry("Neon", "PSTWN", neon), Entry("Spotlight", "PSTWN", spot), Entry("Sunset", "PSTWN", sunset)]
    private static let changes: [Entry] = [Entry("Before after", "PSTWN", beforeAfter), Entry("Pair", "PSTWN", pair), Entry("Before after", "PSTWN", beforeAfter)]
    private static let slides: [Entry] = [Entry("Points", "K", slidesPoints), Entry("Panorama", "K", slidesPanorama), Entry("Wave", "K", slidesWave), Entry("Photos", "K", slidesPhotos), Entry("Big numbers", "K", slidesNumbers)]
    private static let videos: [Entry] = [Entry("Person", "H", thumbPerson), Entry("Full photo", "H", thumbPhoto), Entry("Versus", "H", versus), Entry("Number", "H", thumbNumber), Entry("Zoom", "H", thumbZoom), Entry("Blocks", "H", thumbBlocks), Entry("Slant", "H", thumbSlant)]
}

/// Canvas shapes of the templates.
nonisolated enum TemplateFormat: String, CaseIterable, Identifiable, Sendable {
    case post = "Post", square = "Square", story = "Story", wide = "Wide", pin = "Pin", flyer = "Flyer", card = "Card", video = "Thumbnail", slides = "Carousel"
    var id: Self { self }
    var size: CGSize {
        switch self {
        case .post: CGSize(width: 1080, height: 1350)
        case .square: CGSize(width: 1080, height: 1080)
        case .story: CGSize(width: 1080, height: 1920)
        case .wide: CGSize(width: 1600, height: 900)
        case .pin: CGSize(width: 1000, height: 1500)
        case .flyer: CGSize(width: 1654, height: 2339)
        case .card: CGSize(width: 1500, height: 2100)
        case .video: CGSize(width: 1280, height: 720)
        case .slides: CGSize(width: 3240, height: 1350)
        }
    }
    var pages: Int { self == .slides ? 3 : 1 }
    init?(letter: Character) {
        guard let n = Array("PSTWNFCHK").firstIndex(of: letter) else { return nil }
        self = [.post, .square, .story, .wide, .pin, .flyer, .card, .video, .slides][n]
    }
}

/// A built-in template: what is needed to show it in a list and to draw it when it is wanted.
nonisolated struct Design: Identifiable, Hashable, Sendable {
    /// Stays the same between versions, favourites are stored under it.
    let id: String
    let name: String, category: String, layout: String
    let format: TemplateFormat, animated: Bool
    fileprivate let kind: Character, pick: Int, palette: Palette, look: Look, words: Words, turn: Int

    static func == (a: Design, b: Design) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    /// Every word has to be in there somewhere.
    func matches(_ search: String) -> Bool {
        let all = "\(name) \(category) \(format.rawValue) \(layout) \(words.title) \(words.kicker)\(animated ? " animated" : "")"
        return search.split(separator: " ").allSatisfy { all.localizedCaseInsensitiveContains($0) }
    }
    /// A colour of the design, for its place in a list until the picture is there.
    var tint: RGBA { palette.soft }

    func project() -> Project {
        var b = Board(size: format.size, pages: format.pages, palette: palette, look: look, words: words, turn: turn)
        Layouts.pools[kind]![pick].draw(&b)
        var p = Project(name: name, width: b.W, height: b.H, background: b.back)
        p.layers = b.layers; p.pages = format.pages; p.isTemplate = true; p.templateCategory = category
        if animated { Self.animate(&p) }
        return p
    }
    /// Words and pictures come in one after the other. What lies behind them stays.
    private static func animate(_ p: inout Project) {
        let moving = p.layers.indices.filter { p.layers[$0].text != nil || p.layers[$0].name == "Photo" && p.layers[$0].size.width < p.width * 0.95 }
        for (n, i) in moving.enumerated() {
            p.layers[i].animation.kind = p.layers[i].text == nil ? .scale : .driftUp
            p.layers[i].animation.delay = min(Double(n) * 0.22, 2.4)
        }
        p.animationLength = 6
    }
}

nonisolated enum Briefs {
    /// Every text three times: as a post, as a story and in a third shape, each with its own layout, colours and fonts.
    static let designs: [Design] = {
        var all: [Design] = []
        for (c, block) in (shop + life + work + moments).enumerated() {
            let (category, moods, rows) = block
            let usual = moods.split(separator: ",").compactMap { Mood(rawValue: String($0)) }
            var seen: [Character: Int] = [:]
            for (n, line) in rows.split(separator: "\n").enumerated() {
                let f = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
                guard f.count == 9, let kind = f[8].first, let pool = Layouts.pools[kind] else { assertionFailure("Broken line: \(line)"); continue }
                let own = f[8].split(separator: ":").dropFirst().first.map { $0.split(separator: ",").compactMap { Mood(rawValue: String($0)) } } ?? [], tone = own.isEmpty ? usual : own
                let art = f[7].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                var w = Words(kicker: f[1], title: f[2], sub: f[3], cta: f[4], big: f[5], items: f[6].split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) })
                w.scenes = art
                let cut = art.compactMap(ArtThing.init(rawValue:)), people: Set<ArtThing> = [.woman, .man, .girl, .boy], goods = cut.filter { !people.contains($0) }
                w.things = (kind == "t" ? cut : goods.isEmpty ? cut : goods).map(\.rawValue)
                let k = seen[kind, default: 0]; seen[kind] = k + 1
                var used = Set<String>()
                for v in 0..<3 {
                    let letter = shape(kind, v, n + c), format = TemplateFormat(letter: letter)!
                    let fits = pool.indices.filter { pool[$0].formats.contains(letter) && pool[$0].suits(w) }
                    guard !fits.isEmpty else { assertionFailure("No layout for \(letter): \(line)"); continue }
                    // Walks through the layouts so that neighbours differ, and no text gets the same one twice if there are enough.
                    var pick = fits[(c * 5 + k * 3 + v) % fits.count]
                    for step in 1..<max(fits.count, 2) where used.contains(pool[pick].name) { pick = fits[(c * 5 + k * 3 + v + step) % fits.count] }
                    used.insert(pool[pick].name)
                    let mood = tone[(n + v) % tone.count], turn = c * 131 + n * 17 + v * 7
                    all.append(Design(id: "\(category)/\(f[0])/\(v)", name: f[0], category: category, layout: pool[pick].name, format: format, animated: format == .story && (n + c) % 3 == 0, kind: kind, pick: pick, palette: mood.palettes[(c * 3 + n * 2 + v) % mood.palettes.count], look: mood.looks[(c + n + v * 2) % mood.looks.count], words: w, turn: turn))
                }
            }
        }
        return all
    }()
    static var categories: [String] { (moments + shop + life + work).map(\.0) }

    private static func shape(_ kind: Character, _ v: Int, _ n: Int) -> Character {
        switch kind {
        case "k": "K"
        case "t": "H"
        case "m", "h": Array("FTP")[v]
        case "i": Array("CTS")[v]
        case "o", "v", "c", "z": Array(n.isMultiple(of: 2) ? "PTS" : "PTN")[v]
        default: v == 0 ? "P" : v == 1 ? "T" : Array("SWN")[n % 3]
        }
    }
}

nonisolated extension Layouts.Entry {
    /// Some designs need certain words or pictures.
    func suits(_ w: Words) -> Bool {
        switch name {
        case "Burst", "Percent", "Coupon", "Tag", "Halves", "Bento": !w.big.isEmpty && (w.big.count <= 14 || name == "Halves") && (!["Burst", "Tag", "Bento"].contains(name) || !w.things.isEmpty)
        case "Date", "Calendar": w.big.range(of: #"^\d{1,2} [A-Za-z]{3,9}$"#, options: .regularExpression) != nil
        case "Echo": w.title.count <= 14
        case "Neon": w.title.count <= 24
        case "Rays", "Big word", "Two tone", "Stripes", "Sticker", "Spotlight", "Studio", "Niche", "Rising", "Editorial", "Halo", "Shelf", "Person", "Wave", "Line-up", "Versus": !w.things.isEmpty
        case "Points", "Notes": !w.things.isEmpty && w.items.count >= 2
        case "Big numbers": w.items.allSatisfy { $0.contains(":") }
        case "Number": !w.things.isEmpty && !w.big.isEmpty
        default: true
        }
    }
}
