import SwiftUI

nonisolated enum ToolCategory: String, CaseIterable, Identifiable, Sendable {
    case photo = "Photo", product = "Product", create = "Create", video = "Video", layout = "Layouts", capture = "Capture"
    var id: Self { self }
}

/// Every tool in the app. The raw value is stored for pins and recents, so it never changes.
nonisolated enum ToolID: String, CaseIterable, Identifiable, Sendable {
    case removeBackground, aiShadows, aiBackgrounds, retouch, expand, upscale, enhance, recolor, splash, filter, outline, straighten
    case productPhoto, showcase, tryOn, ghostMannequin, changeProduct, aiMockups, batch
    case aiEdit, blend, aiImages, aiLogos, profilePhoto, fancyText, qrCode, magicWriter
    case aiVideo, videoWords, aiActors, reels, trimVideo, videoSpeed, upscaleVideo, videoToGIF
    case resize, collage, carousel, threads, blank
    case camera, ringLight

    var id: Self { self }

    private var facts: (title: String, symbol: String, subtitle: String, category: ToolCategory) {
        switch self {
        case .removeBackground: ("Cut Out", "person.and.background.dotted", "Lift the subject off its background", .photo)
        case .aiShadows: ("3D Shadow", "sun.max", "A real shadow you light by hand", .photo)
        case .aiBackgrounds: ("New Background", "photo.artframe", "Studio sets, or a scene you describe", .photo)
        case .retouch: ("Erase Objects", "eraser", "Paint over it and it's gone", .photo)
        case .expand: ("Extend Photo", "arrow.up.left.and.arrow.down.right", "Grow the picture past its edges", .photo)
        case .upscale: ("Upscale", "arrow.up.right.square", "Two or four times the pixels", .photo)
        case .enhance: ("Restore", "wand.and.sparkles", "Fix soft, noisy or faded photos", .photo)
        case .recolor: ("Recolour", "paintpalette", "Change the colour of one thing", .photo)
        case .splash: ("Colour Splash", "circle.lefthalf.filled", "One thing in colour, the rest quiet", .photo)
        case .filter: ("Filters", "camera.filters", "Looks and light in one place", .photo)
        case .outline: ("Sticker Outline", "circle.dashed", "Cut out with a bold edge", .photo)
        case .straighten: ("Straighten", "level", "Level the horizon", .photo)
        case .productPhoto: ("Product Shots", "shippingbox", "Studio pictures from one photo", .product)
        case .showcase: ("Showcase", "figure.stand", "Your product with a model or in a scene", .product)
        case .tryOn: ("Try On", "tshirt", "Put a garment on a person", .product)
        case .ghostMannequin: ("Ghost Mannequin", "hanger", "Clothes that hold their shape", .product)
        case .changeProduct: ("Swap Product", "arrow.triangle.2.circlepath", "Same scene, another product", .product)
        case .aiMockups: ("Mockups", "mug", "Your logo on real things", .product)
        case .batch: ("Batch Edit", "square.stack.3d.up", "One edit for many photos", .product)
        case .aiEdit: ("Edit with Words", "text.bubble", "Say what should change", .create)
        case .blend: ("Blend Photos", "circle.lefthalf.filled.righthalf.striped.horizontal", "Merge pictures into one", .create)
        case .aiImages: ("Create Images", "sparkles", "Pictures from a description", .create)
        case .aiLogos: ("Logo Maker", "seal", "Marks for your brand", .create)
        case .profilePhoto: ("Portraits", "person.crop.circle", "Profile pictures from one selfie", .create)
        case .fancyText: ("Fancy Text", "textformat", "Lettering with style", .create)
        case .qrCode: ("QR Code", "qrcode", "A code for any link", .create)
        case .magicWriter: ("Copywriter", "pencil.and.scribble", "Listings, captions and ads", .create)
        case .aiVideo: ("Photo to Video", "video", "Bring a picture to life", .video)
        case .videoWords: ("Edit Video with Words", "video.badge.waveform", "Say what should change in a clip", .video)
        case .aiActors: ("Presenter Video", "person.wave.2", "A portrait that reads your script", .video)
        case .reels: ("Reels", "play.rectangle.on.rectangle", "Fill a template with your clips", .video)
        case .trimVideo: ("Trim Video", "timeline.selection", "Keep the best part", .video)
        case .videoSpeed: ("Video Speed", "gauge.with.dots.needle.67percent", "Slow motion to time-lapse", .video)
        case .upscaleVideo: ("Upscale Video", "arrow.up.right.video", "Small videos, sharp on big screens", .video)
        case .videoToGIF: ("GIF Maker", "photo.stack", "A loop from any video", .video)
        case .resize: ("Resize", "aspectratio", "The right size for every shop and feed", .layout)
        case .collage: ("Collage", "square.grid.2x2", "Several photos in one", .layout)
        case .carousel: ("Carousel", "rectangle.split.3x1", "One wide design, many slides", .layout)
        case .threads: ("Photo Set", "rectangle.stack", "Matching pictures for a thread", .layout)
        case .blank: ("Blank Canvas", "square.dashed", "Start from nothing", .layout)
        case .camera: ("Camera", "camera", "Shoot straight into the editor", .capture)
        case .ringLight: ("Ring Light", "circle.circle", "Your screen as a light", .capture)
        }
    }
    var title: String { facts.title }
    var symbol: String { facts.symbol }
    var subtitle: String { facts.subtitle }
    var category: ToolCategory { facts.category }

    /// Needs a fal.ai key for everything it does.
    var isCloud: Bool {
        switch self {
        case .productPhoto, .showcase, .tryOn, .ghostMannequin, .changeProduct, .aiMockups, .aiEdit, .blend, .aiLogos, .profilePhoto, .videoWords, .aiActors: true
        default: false
        }
    }

    func matches(_ search: String) -> Bool { "\(title) \(subtitle) \(category.rawValue)".localizedCaseInsensitiveContains(search) }
}

extension ToolID {
    /// Tools that are really a way to start a design go straight to the editor.
    var editorStart: (() -> EditorSession)? {
        switch self {
        case .fancyText: {
            var p = Project(name: "Fancy text", width: 1080, height: 1080, background: .transparent), t = TextStyles.all[0].apply(to: TextSpec())
            t.text = "Hello"
            t.fontSize = 220
            let l = Layer.text(t, center: CGPoint(x: 540, y: 540))
            p.layers = [l]
            return EditorSession(project: p, initialPanel: .textStyle, selectLayer: l.id)
        }
        default: nil
        }
    }
    var color: Color {
        switch category {
        case .photo: .teal
        case .product: .orange
        case .create: .indigo
        case .video: .pink
        case .layout: .blue
        case .capture: .green
        }
    }
}

/// Shows the screen of a tool.
struct ToolHost: View {
    let tool: ToolID
    var body: some View {
        switch tool {
        case .removeBackground: CutoutScreen()
        case .aiShadows: ShadowScreen()
        case .aiBackgrounds: BackgroundScreen()
        case .retouch: RetouchScreen()
        case .expand: ExpandScreen()
        case .upscale: UpscaleScreen()
        case .enhance: RestoreScreen()
        case .recolor: RecolorScreen()
        case .splash: SplashScreen()
        case .filter: FilterScreen()
        case .outline: OutlineScreen()
        case .straighten: StraightenScreen()
        case .productPhoto, .showcase, .tryOn, .ghostMannequin, .changeProduct, .aiMockups, .aiEdit, .blend, .aiImages, .aiLogos, .profilePhoto: GenerateScreen(tool: tool)
        case .magicWriter: WriterScreen()
        case .aiVideo: PhotoToVideoScreen()
        case .videoWords: VideoWordsScreen()
        case .aiActors: PresenterScreen()
        case .reels: ReelsScreen()
        case .trimVideo, .videoSpeed, .videoToGIF: VideoScreen(tool: tool)
        case .upscaleVideo: UpscaleVideoScreen()
        case .resize, .blank: CanvasSizeScreen(tool: tool)
        case .collage: CollageScreen()
        case .carousel, .threads: PhotoSetScreen(tool: tool)
        case .qrCode: QRScreen()
        case .camera: CameraScreen(ring: false)
        case .ringLight: CameraScreen(ring: true)
        case .batch, .fancyText: EmptyView()
        }
    }
}
