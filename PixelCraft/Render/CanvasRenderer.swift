import AVFoundation
import CoreGraphics
import CoreVideo
import Foundation
import UIKit

/// Where an animated layer is at time `t`.
nonisolated struct AnimState {
    var alpha = 1.0
    var dx = 0.0, dy = 0.0
    var scale = 1.0
    /// 0...1 of the box revealed, from `edge`.
    var reveal = 1.0
    var kind = LayerAnimation.Kind.none

    static func at(_ layer: Layer, canvas: CGSize, time t: Double?) -> AnimState {
        var s = AnimState()
        guard let t, layer.animation.kind != .none else { return s }
        let raw = min(max((t - layer.animation.delay) / LayerAnimation.duration, 0), 1)
        let e = 1 - pow(1 - raw, 3)
        s.kind = layer.animation.kind
        let dist = min(canvas.width, canvas.height) * 0.12 * (1 - e)
        switch layer.animation.kind {
        case .none: break
        case .fade: s.alpha = e
        case .scale: s.alpha = e; s.scale = 0.6 + 0.4 * e
        case .driftUp: s.alpha = e; s.dy = dist
        case .driftDown: s.alpha = e; s.dy = -dist
        case .driftLeft: s.alpha = e; s.dx = dist
        case .driftRight: s.alpha = e; s.dx = -dist
        case .revealUp, .revealDown, .revealLeft, .revealRight: s.reveal = e
        }
        return s
    }

    /// Visible part of a unit box for reveal animations (top-left unit coordinates).
    var revealUnitRect: CGRect {
        switch kind {
        case .revealUp: CGRect(x: -10, y: 1 - reveal, width: 21, height: reveal + 10)
        case .revealDown: CGRect(x: -10, y: -10, width: 21, height: 10 + reveal)
        case .revealLeft: CGRect(x: 1 - reveal, y: -10, width: reveal + 10, height: 21)
        case .revealRight: CGRect(x: -10, y: -10, width: 10 + reveal, height: 21)
        default: CGRect(x: -10, y: -10, width: 21, height: 21)
        }
    }
}

nonisolated enum CanvasRenderer {
    /// Bakes every visible layer at `scale`, including 3D shadows.
    static func renders(_ project: Project, scale: Double) async -> [UUID: LayerRender] {
        var out: [UUID: LayerRender] = [:]
        for layer in project.layers where !layer.hidden {
            guard var r = LayerBaker.render(layer, scale: scale) else { continue }
            if layer.shadow.mode == .soft3D {
                let key = "export-\(layer.id)-\(layer.appearanceKey)-\(scale)"
                r.shadow = await LayerBaker.softShadow(r.content, layer: layer, key: key)
            }
            out[layer.id] = r
        }
        return out
    }

    static func render(_ project: Project, scale: Double, time: Double? = nil) async -> CGImage? {
        let r = await renders(project, scale: scale)
        return compose(project, renders: r, scale: scale, time: time)
    }

    /// Scale that makes the canvas `maxSide` pixels on its long side.
    static func scale(_ project: Project, maxSide: Double) -> Double {
        min(maxSide / max(project.width, project.height), 8)
    }

    static func thumbnail(_ project: Project, maxSide: Double = 600) async -> CGImage? {
        await render(project, scale: scale(project, maxSide: maxSide))
    }

    /// Draws the canvas from pre-baked layers. Cheap enough to call per video frame.
    static func compose(_ project: Project, renders: [UUID: LayerRender], scale: Double, time: Double?,
                        opaqueBackground: Bool = false) -> CGImage?
    {
        let W = Int((project.width * scale).rounded()), H = Int((project.height * scale).rounded())
        guard let ctx = ImageKit.context(width: W, height: H) else { return nil }
        draw(project, renders: renders, scale: scale, time: time, opaqueBackground: opaqueBackground, width: W, height: H, in: ctx)
        return ctx.makeImage()
    }

    /// The same into a context that is already there, such as the memory of a video frame.
    static func draw(_ project: Project, renders: [UUID: LayerRender], scale: Double, time: Double?, opaqueBackground: Bool, width W: Int, height H: Int, in ctx: CGContext) {
        ctx.interpolationQuality = .high
        // Top-left origin, like the editor.
        ctx.translateBy(x: 0, y: CGFloat(H))
        ctx.scaleBy(x: 1, y: -1)
        let full = CGRect(x: 0, y: 0, width: W, height: H)
        if opaqueBackground, case .transparent = project.background {
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fill(full)
        }
        drawBackground(project.background, in: full, ctx)

        for layer in project.layers where !layer.hidden {
            guard let r = renders[layer.id] else { continue }
            let anim = AnimState.at(layer, canvas: project.size, time: time)
            ctx.saveGState()
            ctx.translateBy(x: (layer.center.x + anim.dx) * scale, y: (layer.center.y + anim.dy) * scale)
            ctx.rotate(by: layer.rotation)
            ctx.scaleBy(x: (layer.flipX ? -1 : 1) * anim.scale, y: (layer.flipY ? -1 : 1) * anim.scale)
            ctx.setAlpha(layer.opacity * anim.alpha)
            ctx.setBlendMode(layer.blend.cg)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            let box = CGRect(x: -layer.size.width * scale / 2, y: -layer.size.height * scale / 2,
                             width: layer.size.width * scale, height: layer.size.height * scale)
            if anim.kind.rawValue.hasPrefix("Reveal") { ctx.clip(to: map(anim.revealUnitRect, into: box)) }
            if let s = r.shadow { draw(s.image, in: map(s.unitRect, into: box), ctx) }
            if let f = r.reflection { draw(f.image, in: map(f.unitRect, into: box), ctx) }
            draw(r.content.image, in: map(r.content.unitRect, into: box), ctx)
            ctx.endTransparencyLayer()
            ctx.restoreGState()
        }
    }

    static func map(_ unit: CGRect, into box: CGRect) -> CGRect {
        CGRect(x: box.minX + unit.minX * box.width, y: box.minY + unit.minY * box.height,
               width: unit.width * box.width, height: unit.height * box.height)
    }

    /// Draws an image upright in a context whose y axis points down.
    static func draw(_ image: CGImage, in rect: CGRect, _ ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
        ctx.restoreGState()
    }

    static func drawBackground(_ fill: Fill, in rect: CGRect, _ ctx: CGContext) {
        switch fill {
        case .transparent: break
        case .color(let c):
            ctx.setFillColor(c.cgColor)
            ctx.fill(rect)
        case .gradient(let g): ContentDrawing.drawGradient(g, in: rect, ctx)
        case .image(let id):
            guard let img = AssetStore.load(id) else { return }
            let s = max(rect.width / CGFloat(img.width), rect.height / CGFloat(img.height))
            let w = CGFloat(img.width) * s, h = CGFloat(img.height) * s
            draw(img, in: CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h), ctx)
        }
    }

    /// Splits a carousel canvas into its pages, left to right.
    static func pages(_ image: CGImage, count: Int) -> [CGImage] {
        guard count > 1 else { return [image] }
        let w = image.width / count
        return (0..<count).compactMap { image.cropping(to: CGRect(x: $0 * w, y: 0, width: w, height: image.height)) }
    }

    // MARK: Video

    /// Renders an animated project to a movie.
    static func exportVideo(_ project: Project, maxSide: Double = 1920, fps: Int32 = 30,
                            progress: (@Sendable (Double) -> Void)? = nil) async throws -> URL
    {
        let scale = scale(project, maxSide: maxSide)
        let renders = await renders(project, scale: scale), frames = Int(project.animationLength * Double(fps))
        let writer = try await MovieWriter(size: CGSize(width: project.width * scale, height: project.height * scale), fps: fps, seconds: project.animationLength)
        for i in 0..<frames {
            try await writer.draw { ctx in
                draw(project, renders: renders, scale: scale, time: Double(i) / Double(fps), opaqueBackground: true, width: Int(writer.size.width), height: Int(writer.size.height), in: ctx)
            }
            progress?(Double(i + 1) / Double(frames))
        }
        return try await writer.finish()
    }
}
