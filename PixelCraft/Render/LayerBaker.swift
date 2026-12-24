import CoreGraphics
import CoreImage
import Foundation
import UIKit

/// A rendered piece of a layer: an image and where it sits relative to the layer box, in units of
/// the box size ((0,0,1,1) is exactly the box; effects that spill out have a larger rect).
nonisolated struct Placed: @unchecked Sendable {
    var image: CGImage
    var unitRect: CGRect
}

/// Everything drawn for one layer, ready to composite.
nonisolated struct LayerRender: @unchecked Sendable {
    var content: Placed
    var shadow: Placed?
    var reflection: Placed?
}

/// Turns a layer into pixels: content, colour effects, outline, border and blur. Shadows and
/// reflections are derived from the result.
nonisolated enum LayerBaker {
    /// Longest side a single layer is ever baked at.
    static let maxSide = 4096.0

    static func pixelSize(_ layer: Layer, scale: Double) -> CGSize {
        var w = max(layer.size.width * scale, 2), h = max(layer.size.height * scale, 2)
        let long = max(w, h)
        if long > maxSide { w *= maxSide / long; h *= maxSide / long }
        return CGSize(width: w.rounded(), height: h.rounded())
    }

    static func cropped(_ image: CGImage, _ part: CGRect?) -> CGImage {
        guard let part else { return image }
        let w = Double(image.width), h = Double(image.height)
        return image.cropping(to: CGRect(x: part.minX * w, y: part.minY * h, width: part.width * w, height: part.height * h).integral) ?? image
    }

    /// The layer's own pixels at `scale` output pixels per canvas pixel.
    static func content(_ layer: Layer, scale: Double) -> Placed? {
        let px = pixelSize(layer, scale: scale)
        let effectiveScale = px.width / max(layer.size.width, 1)
        let base: CGImage?
        switch layer.content {
        case .image(let id):
            guard let src = AssetStore.load(id) else { return nil }
            base = ContentDrawing.placed(cropped(src, layer.crop), size: px, fill: layer.fit == .fill)
        case .text(let spec): base = ContentDrawing.text(spec, size: px, scale: effectiveScale)
        case .shape(let spec): base = ContentDrawing.shape(spec, size: px)
        case .sticker(let e): base = ContentDrawing.sticker(e, size: px)
        case .symbol(let name, let color): base = ContentDrawing.symbol(name, color: color, size: px)
        case .qr(let text, let color):
            base = OnDeviceAI.qrCode(text, color: color.cgColor, pixels: Int(min(px.width, px.height)))
                .flatMap { ContentDrawing.placed($0, size: px, fill: false) }
        }
        guard let base else { return nil }
        return effects(base, layer: layer)
    }

    /// Corner radius, adjustments, filter, outline, border and blur.
    static func effects(_ base: CGImage, layer: Layer) -> Placed? {
        let W = CGFloat(base.width), H = CGFloat(base.height)
        let short = min(W, H)
        let box = CGRect(x: 0, y: 0, width: W, height: H)
        var img = CIImage(cgImage: base)

        if layer.cornerRadius > 0 || layer.frameShape != nil {
            let r = min(layer.cornerRadius, 0.5) * short
            let mask = ContentDrawing.renderer(box.size).image { _ in
                UIColor.white.setFill()
                (layer.frameShape.map { ContentDrawing.path(.plain($0), in: box) } ?? UIBezierPath(roundedRect: box, cornerRadius: r)).fill()
            }
            if let m = mask.cgImage {
                img = img.applyingFilter("CIBlendWithAlphaMask", parameters: [
                    kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: CIImage(cgImage: m),
                ])
            }
        }
        img = layer.adjust.apply(img)
        img = layer.filter.apply(img, intensity: layer.filterIntensity).cropped(to: box)

        // Room for effects that spill outside the box.
        var pad: CGFloat = 0
        if layer.outline.enabled { pad = max(pad, layer.outline.width * short + 2) }
        if layer.blur.kind != .none, ImageKit.hasAlpha(base) { pad = max(pad, layer.blur.radius * short * 2.5) }
        pad = ceil(pad)

        if layer.outline.enabled {
            let w = max(layer.outline.width * short, 1)
            let alpha = img.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 1), "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 1), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            ])
            var grown = alpha.applyingFilter("CIMorphologyMaximum", parameters: [kCIInputRadiusKey: w])
            if layer.outline.smoothness > 0 {
                let s = max(w * layer.outline.smoothness * 0.6, 0.5)
                grown = grown.applyingGaussianBlur(sigma: s)
                    .applyingFilter("CIColorMatrix", parameters: [
                        "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 3), "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: -1),
                    ])
                    .applyingFilter("CIColorClamp")
            }
            let c = layer.outline.color
            let colored = CIImage(color: CIColor(red: c.r, green: c.g, blue: c.b, alpha: c.a))
                .applyingFilter("CIBlendWithAlphaMask", parameters: [
                    kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: grown,
                ])
            img = img.composited(over: colored)
        }

        if layer.blur.kind != .none {
            let r = layer.blur.radius * short
            if !ImageKit.hasAlpha(base) { img = img.clampedToExtent() }
            switch layer.blur.kind {
            case .gaussian: img = img.applyingGaussianBlur(sigma: r)
            case .motion: img = img.applyingFilter("CIMotionBlur", parameters: [kCIInputRadiusKey: r, kCIInputAngleKey: layer.blur.angle * .pi / 180])
            case .none: break
            }
        }

        let outRect = box.insetBy(dx: -pad, dy: -pad)
        guard var cg = ImageKit.ciContext.createCGImage(img.cropped(to: outRect), from: outRect, format: .RGBA8,
                                                        colorSpace: ImageKit.sRGB) else { return nil }
        if layer.border.enabled {
            let bw = max(layer.border.width * short, 1)
            let r = min(layer.cornerRadius, 0.5) * short
            let drawn = ContentDrawing.renderer(outRect.size).image { ctx in
                UIImage(cgImage: cg).draw(at: .zero)
                let rect = CGRect(x: pad + bw / 2, y: pad + bw / 2, width: W - bw, height: H - bw)
                let path = layer.shapeKind.map { ContentDrawing.path(ShapeSpec(kind: $0, points: layer.shapePoints, randomness: layer.shapeRandomness, seed: layer.shapeSeed), in: rect) }
                    ?? layer.frameShape.map { ContentDrawing.path(.plain($0), in: rect) } ?? UIBezierPath(roundedRect: rect, cornerRadius: max(r - bw / 2, 0))
                path.lineWidth = bw
                layer.border.color.uiColor.setStroke()
                path.stroke()
                _ = ctx
            }
            if let b = drawn.cgImage { cg = b }
        }
        return Placed(image: cg, unitRect: CGRect(x: -pad / W, y: -pad / H, width: outRect.width / W, height: outRect.height / H))
    }

    /// Classic drop shadow: the content's alpha, tinted, blurred and offset.
    static func dropShadow(_ content: Placed, layer: Layer) -> Placed? {
        let s = layer.shadow
        let img = CIImage(cgImage: content.image)
        let W = CGFloat(content.image.width) / content.unitRect.width
        let H = CGFloat(content.image.height) / content.unitRect.height
        let short = min(W, H)
        let blur = max(s.blur * short, 0.5)
        let c = s.color
        let tinted = img.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: s.opacity),
            "inputBiasVector": CIVector(x: c.r, y: c.g, z: c.b, w: 0),
        ])
        let pad = ceil(blur * 3)
        let rect = img.extent.insetBy(dx: -pad, dy: -pad)
        let out = tinted.applyingGaussianBlur(sigma: blur).cropped(to: rect)
        guard let cg = ImageKit.ciContext.createCGImage(out, from: rect, format: .RGBA8, colorSpace: ImageKit.sRGB) else { return nil }
        let u = content.unitRect
        return Placed(image: cg, unitRect: CGRect(x: u.minX - pad / W + s.offsetX * short / W,
                                                  y: u.minY - pad / H + s.offsetY * short / H,
                                                  width: rect.width / W, height: rect.height / H))
    }

    /// Mirror image under the layer, fading out.
    static func reflection(_ content: Placed, layer: Layer) -> Placed? {
        let r = layer.reflection
        let src = content.image
        let w = src.width, h = src.height
        guard let ctx = ImageKit.context(width: w, height: h) else { return nil }
        // Flip vertically.
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(src, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let flipped = ctx.makeImage() else { return nil }
        // Fade: opaque at the top of the reflection, transparent after `length` of the layer height.
        let boxH = CGFloat(h) / content.unitRect.height
        let fadeEnd = min(max(r.length * boxH, 1), CGFloat(h))
        let mask = ContentDrawing.renderer(CGSize(width: w, height: h)).image { c in
            let colors = [UIColor(white: 1, alpha: r.opacity).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
            let g = CGGradient(colorsSpace: ImageKit.sRGB, colors: colors, locations: nil)!
            c.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: fadeEnd), options: [])
        }
        guard let m = mask.cgImage else { return nil }
        let faded = CIImage(cgImage: flipped).applyingFilter("CIBlendWithAlphaMask", parameters: [
            kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: CIImage(cgImage: m),
        ])
        guard let out = ImageKit.ciContext.createCGImage(faded, from: CGRect(x: 0, y: 0, width: w, height: h),
                                                         format: .RGBA8, colorSpace: ImageKit.sRGB) else { return nil }
        let u = content.unitRect
        // Mirror about the content's bottom edge (the box bottom), plus the gap.
        let y = 1 + (1 - u.maxY) + r.gap
        return Placed(image: out, unitRect: CGRect(x: u.minX, y: y, width: u.width, height: u.height))
    }

    /// Content, drop shadow and reflection. 3D shadows come from `ShadowEngine` separately.
    static func render(_ layer: Layer, scale: Double) -> LayerRender? {
        guard let content = content(layer, scale: scale) else { return nil }
        var r = LayerRender(content: content)
        if layer.shadow.mode == .drop { r.shadow = dropShadow(content, layer: layer) }
        if layer.reflection.enabled { r.reflection = reflection(content, layer: layer) }
        return r
    }

    /// The 3D shadow for an already-baked layer. `key` names the content, so its shape is read only once.
    static func softShadow(_ content: Placed, layer: Layer, key: String, preview: Bool = false) async -> Placed? {
        guard let s = try? await ShadowEngine.shared.shadow(content.image, key: key, style: layer.shadow, preview: preview) else { return nil }
        let u = content.unitRect
        return Placed(image: s.image, unitRect: CGRect(x: u.minX + s.unitRect.minX * u.width, y: u.minY + s.unitRect.minY * u.height,
                                                       width: s.unitRect.width * u.width, height: s.unitRect.height * u.height))
    }
}

nonisolated extension Layer {
    var shapeKind: ShapeSpec.Kind? { if case .shape(let s) = content { return s.kind }; return nil }
    var shapePoints: Int { if case .shape(let s) = content { return s.points }; return 7 }
    var shapeRandomness: Double { if case .shape(let s) = content { return s.randomness }; return 0.35 }
    var shapeSeed: Int { if case .shape(let s) = content { return s.seed }; return 1 }
}
