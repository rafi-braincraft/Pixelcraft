import CoreGraphics
import Foundation
import UIKit

// MARK: - Layer factories

nonisolated extension Layer {
    static func image(_ asset: String, imageSize: CGSize, in canvas: CGSize, fraction: Double = 0.7,
                      center: CGPoint? = nil, name: String = "Image") -> Layer
    {
        let s = min(canvas.width * fraction / imageSize.width, canvas.height * fraction / imageSize.height)
        return Layer(name: name, content: .image(asset),
                     center: center ?? CGPoint(x: canvas.width / 2, y: canvas.height / 2),
                     size: CGSize(width: imageSize.width * s, height: imageSize.height * s))
    }

    static func text(_ spec: TextSpec, center: CGPoint, name: String = "Text") -> Layer {
        Layer(name: name, content: .text(spec), center: center, size: ContentDrawing.measure(spec))
    }

    static func shape(_ spec: ShapeSpec, center: CGPoint, size: CGSize) -> Layer {
        Layer(name: spec.kind.rawValue, content: .shape(spec), center: center, size: size)
    }

    /// Re-measures a text layer after its text or style changed, keeping its centre.
    mutating func remeasure() {
        if case .text(let spec) = content { size = ContentDrawing.measure(spec) }
    }
}

nonisolated extension Layer {
    /// Shows a drawing that waits for the user's own photo.
    var isSample: Bool { replaceable && TemplateArt.isArt(imageAsset) }
}

// MARK: - Built-in templates

nonisolated enum TemplateLibrary {
    static let placeholderID = "template-placeholder.png"
    static var placeholderIDs: Set<String> { [placeholderID] }

    /// Grey photo placeholder used by template slots until the user picks a photo.
    static func ensurePlaceholder() {
        let url = AssetStore.url(placeholderID)
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        let size = CGSize(width: 800, height: 800)
        let img = ContentDrawing.renderer(size).image { ctx in
            UIColor(white: 0.86, alpha: 1).setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 60).fill()
            let cfg = UIImage.SymbolConfiguration(pointSize: 220, weight: .light)
            if let sym = UIImage(systemName: "photo.badge.plus", withConfiguration: cfg)?
                .withTintColor(UIColor(white: 0.55, alpha: 1), renderingMode: .alwaysOriginal) {
                sym.draw(at: CGPoint(x: (size.width - sym.size.width) / 2, y: (size.height - sym.size.height) / 2))
            }
            _ = ctx
        }
        if let data = img.cgImage.flatMap(ImageKit.pngData) { try? data.write(to: url) }
    }

    /// The first ten templates, with grey places for photos. `Briefs.designs` holds all the others.
    static func builtIn() -> [Project] {
        ensurePlaceholder()
        return [cleanProduct(), marketplaceWhite(), saleBanner(), priceTag(), launch(), minimalStory(),
                quote(), thumbnail(), carousel(), profileRing()]
    }

    private static func slot(_ canvas: CGSize, fraction: Double, center: CGPoint? = nil, shadow: ShadowStyle.Mode = .soft3D) -> Layer {
        var l = Layer.image(placeholderID, imageSize: CGSize(width: 800, height: 800), in: canvas, fraction: fraction, center: center, name: "Photo")
        l.replaceable = true
        l.shadow.mode = shadow
        return l
    }

    private static func t(_ text: String, size: Double, color: RGBA = .black, font: String = "HelveticaNeue-Bold",
                          caps: Bool = false, spacing: Double = 0) -> TextSpec {
        var s = TextSpec()
        s.text = text
        s.fontSize = size
        s.color = color
        s.fontName = font
        s.allCaps = caps
        s.letterSpacing = spacing
        return s
    }

    static func cleanProduct() -> Project {
        var p = Project(name: "Clean Product", width: 1080, height: 1080,
                        background: .gradient(GradientFill(colors: [RGBA(r: 0.97, g: 0.97, b: 0.98), RGBA(r: 0.88, g: 0.89, b: 0.92)])))
        p.templateCategory = "Product"
        p.layers = [
            .text(t("New arrival", size: 40, color: RGBA(r: 0.35, g: 0.36, b: 0.4), font: "AvenirNext-DemiBold", caps: true, spacing: 0.25),
                  center: CGPoint(x: 540, y: 120)),
            slot(p.size, fraction: 0.62, center: CGPoint(x: 540, y: 560)),
            .text(t("Your Brand", size: 56, font: "AvenirNext-Bold"), center: CGPoint(x: 540, y: 970)),
        ]
        p.isTemplate = true
        return p
    }

    static func marketplaceWhite() -> Project {
        var p = Project(name: "Marketplace White", width: 2000, height: 2000, background: .color(.white))
        p.templateCategory = "Product"
        p.layers = [slot(p.size, fraction: 0.8, center: CGPoint(x: 1000, y: 1000))]
        p.isTemplate = true
        return p
    }

    static func saleBanner() -> Project {
        var p = Project(name: "Summer Sale", width: 1080, height: 1350, background: .color(RGBA(r: 0.99, g: 0.47, b: 0.4)))
        p.templateCategory = "Sale"
        var blob = ShapeSpec(kind: .blob, fill: .color(RGBA(r: 1, g: 0.83, b: 0.45)), points: 8, randomness: 0.4, seed: 7)
        blob.seed = 7
        var pill = t("Up to 50% off", size: 52, color: .white, font: "AvenirNext-Bold", caps: true, spacing: 0.08)
        pill.background = RGBA(r: 0.15, g: 0.15, b: 0.2)
        p.layers = [
            .shape(blob, center: CGPoint(x: 540, y: 800), size: CGSize(width: 800, height: 700)),
            .text(t("Summer\nSale", size: 150, color: .white, font: "Futura-CondensedExtraBold", caps: true), center: CGPoint(x: 540, y: 250)),
            slot(p.size, fraction: 0.5, center: CGPoint(x: 540, y: 800)),
            .text(pill, center: CGPoint(x: 540, y: 1220)),
        ]
        p.isTemplate = true
        return p
    }

    static func priceTag() -> Project {
        var p = Project(name: "Price Tag", width: 1080, height: 1080, background: .color(RGBA(r: 0.94, g: 0.92, b: 0.88)))
        p.templateCategory = "Sale"
        var circle = ShapeSpec(kind: .circle, fill: .color(RGBA(r: 0.12, g: 0.12, b: 0.16)))
        circle.seed = 1
        p.layers = [
            slot(p.size, fraction: 0.66, center: CGPoint(x: 520, y: 560)),
            .shape(circle, center: CGPoint(x: 850, y: 230), size: CGSize(width: 260, height: 260)),
            .text(t("$29", size: 96, color: .white, font: "AvenirNext-Heavy"), center: CGPoint(x: 850, y: 230)),
        ]
        p.isTemplate = true
        return p
    }

    static func launch() -> Project {
        var p = Project(name: "Launch", width: 1080, height: 1350, background: .color(RGBA(r: 0.07, g: 0.07, b: 0.1)))
        p.templateCategory = "Social"
        var title = t("Launching\nsoon", size: 130, font: "AvenirNext-Heavy", caps: true)
        title.gradient = GradientFill(colors: [RGBA(r: 0.55, g: 0.8, b: 1), RGBA(r: 0.75, g: 0.5, b: 1)], angle: 0)
        var photo = slot(p.size, fraction: 0.45, center: CGPoint(x: 540, y: 820), shadow: .none)
        photo.reflection.enabled = true
        p.layers = [
            .text(title, center: CGPoint(x: 540, y: 260)),
            photo,
            .text(t("01 · 06 · 2027", size: 44, color: RGBA(r: 0.7, g: 0.7, b: 0.75), font: "AvenirNext-Medium", spacing: 0.2),
                  center: CGPoint(x: 540, y: 1250)),
        ]
        for i in p.layers.indices { p.layers[i].animation.kind = i == 0 ? .driftUp : .fade; p.layers[i].animation.delay = Double(i) * 0.4 }
        p.isTemplate = true
        return p
    }

    static func minimalStory() -> Project {
        var p = Project(name: "Minimal Story", width: 1080, height: 1920, background: .color(.white))
        p.templateCategory = "New Arrival"
        let circle = ShapeSpec(kind: .circle, fill: .color(RGBA(r: 0.93, g: 0.95, b: 0.99)))
        p.layers = [
            .shape(circle, center: CGPoint(x: 540, y: 860), size: CGSize(width: 900, height: 900)),
            slot(p.size, fraction: 0.5, center: CGPoint(x: 540, y: 860)),
            .text(t("Meet the new\ncollection", size: 92, font: "Didot-Bold"), center: CGPoint(x: 540, y: 1500)),
            .text(t("Shop now", size: 44, color: RGBA(r: 0.3, g: 0.45, b: 0.95), font: "AvenirNext-DemiBold", caps: true, spacing: 0.2),
                  center: CGPoint(x: 540, y: 1700)),
        ]
        p.isTemplate = true
        return p
    }

    static func quote() -> Project {
        var p = Project(name: "Quote", width: 1080, height: 1080, background: .gradient(GradientFill.presets[7]))
        p.templateCategory = "Quotes"
        p.layers = [
            .text(t("“", size: 260, color: RGBA(r: 1, g: 1, b: 1, a: 0.8), font: "Georgia-Bold"), center: CGPoint(x: 540, y: 250)),
            .text(t("Make it simple,\nbut significant.", size: 84, color: RGBA(r: 0.15, g: 0.15, b: 0.25), font: "Georgia-Italic"),
                  center: CGPoint(x: 540, y: 560)),
            .text(t("— Your Name", size: 40, color: RGBA(r: 0.3, g: 0.3, b: 0.4), font: "AvenirNext-Medium"), center: CGPoint(x: 540, y: 820)),
        ]
        p.isTemplate = true
        return p
    }

    static func thumbnail() -> Project {
        var p = Project(name: "Video Thumbnail", width: 1280, height: 720, background: .color(RGBA(r: 1, g: 0.85, b: 0.25)))
        p.templateCategory = "Thumbnails"
        var title = t("5 TIPS\nYOU NEED", size: 120, color: .black, font: "Futura-CondensedExtraBold")
        title.strokeColor = .white
        title.strokeWidth = 0.1
        title.alignment = .left
        p.layers = [
            .text(title, center: CGPoint(x: 380, y: 360)),
            slot(p.size, fraction: 0.85, center: CGPoint(x: 960, y: 380), shadow: .drop),
        ]
        p.layers[1].outline.enabled = true
        p.layers[1].outline.width = 0.025
        p.isTemplate = true
        return p
    }

    static func carousel() -> Project {
        var p = Project(name: "3-Slide Carousel", width: 3240, height: 1350, background: .gradient(GradientFill.presets[0]))
        p.templateCategory = "Carousel"
        p.pages = 3
        p.layers = [
            .text(t("Swipe\nto see more →", size: 120, color: .white, font: "AvenirNext-Heavy"), center: CGPoint(x: 540, y: 675)),
            slot(p.size, fraction: 0.8, center: CGPoint(x: 1620, y: 700), shadow: .drop),
            .text(t("Link in bio", size: 90, color: .white, font: "AvenirNext-Bold"), center: CGPoint(x: 2700, y: 675)),
        ]
        p.isTemplate = true
        return p
    }

    static func profileRing() -> Project {
        var p = Project(name: "Profile Ring", width: 1080, height: 1080, background: .color(.white))
        p.templateCategory = "Social"
        let ring = ShapeSpec(kind: .circle, fill: .gradient(GradientFill(colors: [RGBA(r: 0.98, g: 0.6, b: 0.25), RGBA(r: 0.9, g: 0.2, b: 0.6), RGBA(r: 0.45, g: 0.3, b: 0.95)], angle: 45)))
        var photo = slot(p.size, fraction: 0.78, center: CGPoint(x: 540, y: 540), shadow: .none)
        photo.fit = .fill
        photo.size = CGSize(width: 860, height: 860)
        photo.cornerRadius = 0.5
        p.layers = [.shape(ring, center: CGPoint(x: 540, y: 540), size: CGSize(width: 960, height: 960)), photo]
        p.isTemplate = true
        return p
    }
}
