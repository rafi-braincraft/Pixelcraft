import CoreGraphics
import Foundation
import SwiftUI
import UIKit

// MARK: - Colours and fills

nonisolated struct RGBA: Codable, Hashable, Sendable {
    var r: Double, g: Double, b: Double, a: Double = 1

    static let white = RGBA(r: 1, g: 1, b: 1)
    static let black = RGBA(r: 0, g: 0, b: 0)
    static let clear = RGBA(r: 0, g: 0, b: 0, a: 0)

    var cgColor: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
    var uiColor: UIColor { UIColor(red: r, green: g, blue: b, alpha: a) }

    init(r: Double, g: Double, b: Double, a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }

    init(_ color: Color) {
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(r: Double(r), g: Double(g), b: Double(b), a: Double(a))
    }

    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces).uppercased()
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6 || s.count == 8, let v = UInt64(s, radix: 16) else { return nil }
        if s.count == 6 {
            self.init(r: Double((v >> 16) & 0xFF) / 255, g: Double((v >> 8) & 0xFF) / 255, b: Double(v & 0xFF) / 255)
        } else {
            self.init(r: Double((v >> 24) & 0xFF) / 255, g: Double((v >> 16) & 0xFF) / 255,
                      b: Double((v >> 8) & 0xFF) / 255, a: Double(v & 0xFF) / 255)
        }
    }

    var hex: String {
        String(format: "#%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }

    static let palette: [RGBA] = [
        .white, .black, RGBA(r: 0.96, g: 0.96, b: 0.97), RGBA(r: 0.55, g: 0.56, b: 0.6),
        RGBA(r: 0.95, g: 0.27, b: 0.27), RGBA(r: 0.98, g: 0.55, b: 0.2), RGBA(r: 0.99, g: 0.82, b: 0.25),
        RGBA(r: 0.3, g: 0.78, b: 0.45), RGBA(r: 0.2, g: 0.72, b: 0.75), RGBA(r: 0.22, g: 0.47, b: 0.96),
        RGBA(r: 0.45, g: 0.33, b: 0.93), RGBA(r: 0.88, g: 0.35, b: 0.7), RGBA(r: 0.98, g: 0.8, b: 0.82),
        RGBA(r: 0.94, g: 0.89, b: 0.8), RGBA(r: 0.8, g: 0.9, b: 0.98), RGBA(r: 0.85, g: 0.95, b: 0.86),
    ]
}

nonisolated struct GradientFill: Codable, Hashable, Sendable {
    var colors: [RGBA]
    /// Degrees; 0 = left to right, 90 = top to bottom.
    var angle: Double = 90

    static let presets: [GradientFill] = [
        GradientFill(colors: [RGBA(r: 0.99, g: 0.65, b: 0.48), RGBA(r: 0.93, g: 0.33, b: 0.55)]),
        GradientFill(colors: [RGBA(r: 0.53, g: 0.81, b: 0.98), RGBA(r: 0.36, g: 0.36, b: 0.95)]),
        GradientFill(colors: [RGBA(r: 0.98, g: 0.95, b: 0.75), RGBA(r: 0.98, g: 0.7, b: 0.4)]),
        GradientFill(colors: [RGBA(r: 0.66, g: 0.93, b: 0.75), RGBA(r: 0.2, g: 0.62, b: 0.62)]),
        GradientFill(colors: [RGBA(r: 0.12, g: 0.12, b: 0.18), RGBA(r: 0.33, g: 0.24, b: 0.5)]),
        GradientFill(colors: [RGBA(r: 1, g: 1, b: 1), RGBA(r: 0.86, g: 0.87, b: 0.9)]),
        GradientFill(colors: [RGBA(r: 0.97, g: 0.93, b: 0.88), RGBA(r: 0.85, g: 0.75, b: 0.65)]),
        GradientFill(colors: [RGBA(r: 0.99, g: 0.85, b: 0.9), RGBA(r: 0.8, g: 0.83, b: 0.99)]),
        GradientFill(colors: [RGBA(r: 1, g: 0.42, b: 0.42), RGBA(r: 1, g: 0.85, b: 0.24), RGBA(r: 0.3, g: 0.8, b: 0.5)], angle: 0),
    ]

    var swiftUI: LinearGradient {
        let rad = angle * .pi / 180
        let dx = cos(rad) / 2, dy = sin(rad) / 2
        return LinearGradient(colors: colors.map(\.color),
                              startPoint: UnitPoint(x: 0.5 - dx, y: 0.5 - dy), endPoint: UnitPoint(x: 0.5 + dx, y: 0.5 + dy))
    }
}

nonisolated enum Fill: Codable, Hashable, Sendable {
    case transparent
    case color(RGBA)
    case gradient(GradientFill)
    case image(String)
}

// MARK: - Layer styles

nonisolated enum BlendModeOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case normal, multiply, screen, overlay, darken, lighten, colorBurn, colorDodge, softLight, hardLight, difference, luminosity
    var id: Self { self }
    var title: String {
        switch self {
        case .colorBurn: "Color Burn"
        case .colorDodge: "Color Dodge"
        case .softLight: "Soft Light"
        case .hardLight: "Hard Light"
        default: rawValue.capitalized
        }
    }
    var cg: CGBlendMode {
        switch self {
        case .normal: .normal
        case .multiply: .multiply
        case .screen: .screen
        case .overlay: .overlay
        case .darken: .darken
        case .lighten: .lighten
        case .colorBurn: .colorBurn
        case .colorDodge: .colorDodge
        case .softLight: .softLight
        case .hardLight: .hardLight
        case .difference: .difference
        case .luminosity: .luminosity
        }
    }
    var swiftUI: BlendMode {
        switch self {
        case .normal: .normal
        case .multiply: .multiply
        case .screen: .screen
        case .overlay: .overlay
        case .darken: .darken
        case .lighten: .lighten
        case .colorBurn: .colorBurn
        case .colorDodge: .colorDodge
        case .softLight: .softLight
        case .hardLight: .hardLight
        case .difference: .difference
        case .luminosity: .luminosity
        }
    }
}

nonisolated struct Adjustments: Codable, Hashable, Sendable {
    /// All -1...1, 0 = unchanged.
    var brightness = 0.0, contrast = 0.0, saturation = 0.0, vibrance = 0.0, temperature = 0.0, tint = 0.0
    var isIdentity: Bool { self == Adjustments() }
}

nonisolated struct BlurStyle: Codable, Hashable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable { case none = "None", gaussian = "Gaussian", motion = "Motion" }
    var kind: Kind = .none
    /// Fraction of the layer's short side, 0...0.1.
    var radius = 0.02
    var angle = 0.0
}

nonisolated struct OutlineStyle: Codable, Hashable, Sendable {
    var enabled = false
    var color = RGBA.white
    /// Fraction of the layer's short side.
    var width = 0.03
    /// 0...1, rounds the outline.
    var smoothness = 0.5
}

nonisolated struct BorderStyle: Codable, Hashable, Sendable {
    var enabled = false
    var color = RGBA.white
    var width = 0.02
}

nonisolated struct ShadowStyle: Codable, Hashable, Sendable {
    enum Mode: String, Codable, CaseIterable, Sendable { case none = "None", soft3D = "3D", drop = "Drop" }
    var mode: Mode = .none
    var color = RGBA.black
    // Drop shadow: blur and offset as fractions of the layer's short side.
    var opacity = 0.45
    var blur = 0.04
    var offsetX = 0.0
    var offsetY = 0.03
    // 3D, in ShadowKit's terms: the sun on a pad seen from above (+y toward the camera), its height and size.
    var strength = 1.0
    var padX = -1.0
    var padY = 0.3
    var height = 0.7
    var lightSize = 0.15
    /// How far the product floats, as a fraction of its height.
    var lift = 0.0
    var darkness = 1.0
    /// A `Shadow3D.Light.Preset`. "auto" reads the light from the picture; nil uses the pad as it is.
    var preset: String? = "auto"
}

nonisolated struct ReflectionStyle: Codable, Hashable, Sendable {
    var enabled = false
    /// Gap and length as fractions of the layer height.
    var gap = 0.0
    var length = 0.4
    var opacity = 0.35
}

nonisolated struct LayerAnimation: Codable, Hashable, Sendable {
    enum Kind: String, Codable, CaseIterable, Identifiable, Sendable {
        case none = "None", fade = "Fade", scale = "Scale"
        case driftUp = "Drift Up", driftDown = "Drift Down", driftLeft = "Drift Left", driftRight = "Drift Right"
        case revealUp = "Reveal Up", revealDown = "Reveal Down", revealLeft = "Reveal Left", revealRight = "Reveal Right"
        var id: Self { self }
    }
    var kind: Kind = .none
    /// Seconds before the layer starts animating in.
    var delay = 0.0
    static let duration = 0.8
}

nonisolated enum TextAlign: String, Codable, CaseIterable, Sendable {
    case left, center, right
    var ns: NSTextAlignment { self == .left ? .left : self == .center ? .center : .right }
}

nonisolated struct TextSpec: Codable, Hashable, Sendable {
    var text = "Your text"
    var fontName = "HelveticaNeue-Bold"
    /// In canvas pixels.
    var fontSize = 96.0
    var color = RGBA.black
    var gradient: GradientFill? = nil
    var alignment = TextAlign.center
    var allCaps = false
    var letterSpacing = 0.0
    var lineSpacing = 0.0
    var strokeColor: RGBA? = nil
    /// Fraction of the font size.
    var strokeWidth = 0.08
    var glow: RGBA? = nil
    /// Pill behind the text.
    var background: RGBA? = nil
}

nonisolated struct ShapeSpec: Codable, Hashable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case rectangle = "Square", circle = "Circle", blob = "Blob", star = "Star", heart = "Heart"
        case arch = "Arch", half = "Half Circle", ring = "Ring", triangle = "Triangle", diamond = "Diamond", hexagon = "Hexagon", burst = "Badge", sparkle = "Sparkle", flower = "Flower", leaf = "Leaf", moon = "Moon", bolt = "Bolt", plus = "Plus", arrow = "Arrow"
        case bubble = "Speech Bubble", ticket = "Ticket", ribbon = "Ribbon", brush = "Brush", squiggle = "Squiggle", wave = "Wave", rays = "Rays", stripes = "Stripes", dots = "Dots", checks = "Checks", confetti = "Confetti"

        /// Whether the number of points changes anything.
        var countsPoints: Bool { [.blob, .burst, .flower, .squiggle, .wave, .rays, .stripes, .dots, .checks, .confetti].contains(self) }
        /// Whether `randomness` changes anything: the wobble of a blob, the width of a ring, the depth of a badge.
        var hasAmount: Bool { [.blob, .ring, .burst, .wave, .dots].contains(self) }
        /// Shapes a photo can be cut to.
        static let frames: [Kind] = [.circle, .arch, .blob, .heart, .star, .hexagon, .diamond, .flower, .burst, .half, .ticket, .bubble, .leaf]
    }
    var kind: Kind = .rectangle
    var fill: Fill = .color(RGBA(r: 0.93, g: 0.93, b: 0.95))
    /// Corners, petals, rays or how many times a pattern repeats.
    var points = 7
    /// See `Kind.hasAmount`.
    var randomness = 0.35
    var seed = 1

    /// A shape as it starts out, and as photos are cut to it.
    static func plain(_ kind: Kind) -> ShapeSpec { kind == .blob ? ShapeSpec(kind: .blob, points: 6, randomness: 0.7, seed: 5) : ShapeSpec(kind: kind) }
}

nonisolated enum ImageFit: String, Codable, Sendable { case fit, fill }

nonisolated enum LayerContent: Codable, Hashable, Sendable {
    case image(String)
    case text(TextSpec)
    case shape(ShapeSpec)
    case sticker(String)
    case symbol(String, RGBA)
    case qr(String, RGBA)

    var kindName: String {
        switch self {
        case .image: "Image"
        case .text: "Text"
        case .shape(let s): s.kind.rawValue
        case .sticker: "Sticker"
        case .symbol: "Icon"
        case .qr: "QR Code"
        }
    }
}

// MARK: - Layer

nonisolated struct Layer: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var content: LayerContent
    /// Centre and size of the layer box in canvas pixels.
    var center: CGPoint
    var size: CGSize
    /// Radians, clockwise.
    var rotation = 0.0
    var flipX = false
    var flipY = false
    var opacity = 1.0
    var blend = BlendModeOption.normal
    var locked = false
    var hidden = false
    /// Template slot: tapping it in a template asks for a new photo.
    var replaceable = false
    var fit = ImageFit.fit
    /// The part of the picture that shows, in units of it from its top left corner. Nil is all of it.
    var crop: CGRect?
    /// Fraction of the short side, 0...0.5.
    var cornerRadius = 0.0
    /// Cuts a picture to a shape.
    var frameShape: ShapeSpec.Kind?
    var adjust = Adjustments()
    var filter = FilterKind.none
    var filterIntensity = 1.0
    var blur = BlurStyle()
    var outline = OutlineStyle()
    var border = BorderStyle()
    var shadow = ShadowStyle()
    var reflection = ReflectionStyle()
    var animation = LayerAnimation()

    var isImage: Bool { if case .image = content { return true }; return false }
    var isText: Bool { if case .text = content { return true }; return false }

    var imageAsset: String? { if case .image(let a) = content { return a }; return nil }

    var text: TextSpec? {
        get { if case .text(let t) = content { return t }; return nil }
        set { if let newValue { content = .text(newValue) } }
    }

    /// Everything that affects the layer's pixels (not where it sits), used as a render cache key.
    var appearanceKey: Int {
        var copy = self
        copy.center = .zero
        copy.rotation = 0
        copy.opacity = 1
        copy.blend = .normal
        copy.locked = false
        copy.hidden = false
        copy.replaceable = false
        copy.name = ""
        copy.animation = LayerAnimation()
        copy.shadow = ShadowStyle()
        copy.reflection = ReflectionStyle()
        copy.flipX = false
        copy.flipY = false
        return copy.hashValue
    }

    var frame: CGRect { CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height) }
}

// MARK: - Project

nonisolated struct Project: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name = "Untitled"
    var width = 1080.0
    var height = 1080.0
    var background = Fill.color(.white)
    var layers: [Layer] = []
    /// Carousel pages: the canvas is split into this many equal slices left to right on export.
    var pages = 1
    /// Animated export length in seconds.
    var animationLength = 6.0
    var created = Date()
    var modified = Date()
    var folderID: UUID? = nil
    var deletedAt: Date? = nil
    var isTemplate = false
    var templateCategory: String? = nil

    var size: CGSize { CGSize(width: width, height: height) }
    var isAnimated: Bool { layers.contains { $0.animation.kind != .none } }

    /// Every asset id the project refers to.
    var assetIDs: Set<String> {
        var s = Set<String>()
        if case .image(let a) = background { s.insert(a) }
        for l in layers { if case .image(let a) = l.content { s.insert(a) } }
        return s
    }

    func layer(_ id: UUID?) -> Layer? { layers.first { $0.id == id } }
    func index(of id: UUID?) -> Int? { layers.firstIndex { $0.id == id } }
}

nonisolated struct Folder: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var created = Date()
}

// MARK: - Canvas sizes

nonisolated struct CanvasPreset: Identifiable, Hashable, Sendable {
    var id: String { name }
    var name: String
    var width: Double
    var height: Double
    var symbol: String

    static let all: [CanvasPreset] = [
        CanvasPreset(name: "Square", width: 1080, height: 1080, symbol: "square"),
        CanvasPreset(name: "Portrait 4:5", width: 1080, height: 1350, symbol: "rectangle.portrait"),
        CanvasPreset(name: "Story 9:16", width: 1080, height: 1920, symbol: "iphone"),
        CanvasPreset(name: "Landscape 4:3", width: 1440, height: 1080, symbol: "rectangle"),
        CanvasPreset(name: "Landscape 16:9", width: 1920, height: 1080, symbol: "rectangle.ratio.16.to.9"),
        CanvasPreset(name: "Instagram Post", width: 1080, height: 1350, symbol: "camera"),
        CanvasPreset(name: "Instagram Story", width: 1080, height: 1920, symbol: "camera.circle"),
        CanvasPreset(name: "Reel / TikTok", width: 1080, height: 1920, symbol: "play.rectangle"),
        CanvasPreset(name: "Amazon", width: 2000, height: 2000, symbol: "cart"),
        CanvasPreset(name: "Etsy", width: 2700, height: 2025, symbol: "bag"),
        CanvasPreset(name: "Shopify Square", width: 2048, height: 2048, symbol: "storefront"),
        CanvasPreset(name: "Shopify Portrait", width: 1600, height: 2000, symbol: "storefront"),
        CanvasPreset(name: "Shopify Landscape", width: 2000, height: 1600, symbol: "storefront"),
        CanvasPreset(name: "eBay", width: 1600, height: 1600, symbol: "tag"),
        CanvasPreset(name: "Poshmark", width: 1080, height: 1080, symbol: "hanger"),
        CanvasPreset(name: "Depop", width: 1280, height: 1280, symbol: "tshirt"),
        CanvasPreset(name: "Mercari", width: 1080, height: 1080, symbol: "shippingbox"),
        CanvasPreset(name: "YouTube Thumbnail", width: 1280, height: 720, symbol: "play.tv"),
        CanvasPreset(name: "Facebook Post", width: 1200, height: 630, symbol: "person.2"),
        CanvasPreset(name: "X / Twitter Post", width: 1600, height: 900, symbol: "bubble.left"),
        CanvasPreset(name: "Pinterest Pin", width: 1000, height: 1500, symbol: "pin"),
        CanvasPreset(name: "Profile Photo", width: 1080, height: 1080, symbol: "person.crop.circle"),
    ]

    static let maxSide = 6000.0
}
