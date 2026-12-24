//
//  Compositor.swift
//  ShadowKit
//

import CoreGraphics
import Foundation

extension Shadow3D {
    /// How a shadow is drawn: its colour and opacity, and the backdrop under everything (nil = transparent).
    nonisolated public struct Style: Equatable, Hashable, Sendable {
        /// Shadow colour, sRGB 0...1. Black by default; on a backdrop any other colour tints the shadow (it is multiplied
        /// in, so a light colour gives a faint shadow).
        public var color: SIMD3<Float>
        /// 0...1. Lightens the shadow; `darkness` in the engine's render can also deepen it.
        public var opacity: Float
        /// Backdrop colour, sRGB 0...1, or nil for a transparent picture (the shadow is then a layer of `color` with
        /// alpha).
        public var backdrop: SIMD3<Float>?

        public init(color: SIMD3<Float> = .zero, opacity: Float = 1, backdrop: SIMD3<Float>? = SIMD3(1, 1, 1)) {
            self.color = color
            self.opacity = opacity
            self.backdrop = backdrop
        }

        public static let white = Style()
        public static let transparent = Style(backdrop: nil)
    }

    /// Puts a shadow under a cutout. Changing the style (colour, opacity, backdrop) only needs this, not a new render.
    nonisolated public enum Compositor {
        /// The picture at the cutout's size: the backdrop, then the shadow, then the cutout.
        ///
        /// `shadow` is the shadow's opacity as a grayscale image (white = full shadow), of any size; it is stretched over
        /// the cutout. `Shadow3D.Shadow.mask` is one. On a backdrop the shadow colour is multiplied in,
        /// `backdrop x (1 - a x opacity x (1 - colour))`. With no backdrop the shadow is a layer of that colour with alpha
        /// `a x opacity`. nil `shadow` gives the cutout on the backdrop alone.
        public static func composite(cutout: CGImage, shadow: CGImage?, style: Style = .white) -> CGImage? {
            let w = cutout.width, h = cutout.height
            guard let ctx = Images.context(width: w, height: h) else { return nil }
            let rect = CGRect(x: 0, y: 0, width: w, height: h)
            ctx.interpolationQuality = .high
            if let b = style.backdrop {
                ctx.setFillColor(cgColor(b))
                ctx.fill(rect)
            }
            if let shadow, style.opacity > 0 {
                ctx.saveGState()
                ctx.clip(to: rect, mask: shadow)   // grayscale samples act as alpha: white paints fully
                ctx.setBlendMode(style.backdrop == nil ? .normal : .multiply)
                ctx.setFillColor(cgColor(style.color, alpha: style.opacity))
                ctx.fill(rect)
                ctx.restoreGState()
            }
            ctx.draw(cutout, in: rect)
            return ctx.makeImage()
        }

        /// The shadow alone as a transparent RGBA image of `width` x `height` (normally the cutout's size): `color` with
        /// alpha = shadow x `opacity`. For apps that stack their own layers: draw this, then the cutout, at the same frame.
        public static func shadowLayer(_ shadow: CGImage, width: Int, height: Int, color: SIMD3<Float> = .zero,
                                       opacity: Float = 1) -> CGImage? {
            guard let ctx = Images.context(width: width, height: height) else { return nil }
            let rect = CGRect(x: 0, y: 0, width: width, height: height)
            ctx.interpolationQuality = .high
            ctx.clip(to: rect, mask: shadow)
            ctx.setFillColor(cgColor(color, alpha: opacity))
            ctx.fill(rect)
            return ctx.makeImage()
        }

        /// A classic 2D drop shadow (no 3D model): the cutout's silhouette offset and blurred. `offset` and `blur` are
        /// fractions of the cutout's width; +y moves the shadow down.
        public static func dropShadow(cutout: CGImage, offset: CGVector = CGVector(dx: 0.02, dy: 0.025),
                                      blur: CGFloat = 0.02, style: Style = .white) -> CGImage? {
            let w = cutout.width, h = cutout.height
            guard let ctx = Images.context(width: w, height: h) else { return nil }
            let rect = CGRect(x: 0, y: 0, width: w, height: h)
            if let b = style.backdrop {
                ctx.setFillColor(cgColor(b))
                ctx.fill(rect)
            }
            let scale = CGFloat(w)
            // Core Graphics is y-up, so a downward offset is negative.
            ctx.setShadow(offset: CGSize(width: offset.dx * scale, height: -offset.dy * scale), blur: blur * scale * 2,
                          color: cgColor(style.color, alpha: style.opacity))
            ctx.draw(cutout, in: rect)
            return ctx.makeImage()
        }

        static func cgColor(_ c: SIMD3<Float>, alpha: Float = 1) -> CGColor {
            CGColor(srgbRed: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: CGFloat(min(max(alpha, 0), 1)))
        }
    }
}
