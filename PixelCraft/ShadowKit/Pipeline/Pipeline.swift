//
//  Pipeline.swift
//  ShadowKit
//

import CoreGraphics
import Foundation

extension Shadow3D {
    /// Everything `makeImage(from:engine:...)` made, so an app can keep the parts: re-render the shadow for another
    /// light from `subject`, re-composite with another style from `shadow`, or save the `cutout`.
    nonisolated public struct Output: Sendable {
        /// The cutout the shadow was made for (padded to the canvas aspect, if one was asked).
        public let cutout: CGImage
        public let subject: Subject
        public let shadow: Shadow
        /// The finished picture.
        public let image: CGImage
    }

    /// Photo -> cutout -> 3D shadow -> finished picture, in one call. Needs both `Cutout/` and `Shadow/`.
    ///
    /// A photo that is already a cutout (has transparency) keeps its own; any other photo has its background removed
    /// on the device. `canvasAspect` (width / height, e.g. 4.0 / 3.0) adds transparent room around the subject so
    /// its shadow is not cut off; nil keeps the photo's frame. `light` nil = the `.auto` preset.
    @available(iOS 17.0, macOS 14.0, *)
    public static func makeImage(from photo: CGImage, engine: Engine, light: Light? = nil, lift: Float = 0,
                                 darkness: Float = 1, style: Style = .white,
                                 canvasAspect: CGFloat? = nil) async throws -> Output {
        let cutout = try await Cutout.makeCutout(from: photo, canvasAspect: canvasAspect)
        let subject = try await engine.prepare(cutout)
        let shadow = try await engine.shadow(for: subject, light: light ?? subject.autoLight, lift: lift, darkness: darkness)
        guard let image = shadow.composite(with: cutout, style: style) else { throw Failure.resourceCreation }
        return Output(cutout: cutout, subject: subject, shadow: shadow, image: image)
    }
}
