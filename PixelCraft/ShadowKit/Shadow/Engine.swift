//
//  Engine.swift
//  ShadowKit
//

import CoreGraphics
import CoreML
import Foundation

extension Shadow3D {
    /// A cutout whose 3D shape has been read by `Engine.prepare`, ready for any number of lights.
    nonisolated public struct Subject: Sendable {
        /// The cutout as given: its size is the canvas every shadow of this subject covers.
        public let cutout: CGImage
        /// The camera's angle above the floor, as the shape model estimated it from the photo, degrees.
        public let cameraPitchDegrees: Float
        /// The light direction read from the cutout's shading, for the `.auto` preset; nil when too flat to tell.
        public let lightEstimate: LightEstimate?
        let prepared: OnDeviceShadow.Prepared

        /// The `.auto` preset's light for this cutout.
        public var autoLight: Light { Light.preset(.auto, estimate: lightEstimate) }
    }

    /// One rendered shadow.
    nonisolated public struct Shadow: Sendable {
        /// The shadow's opacity over the whole canvas as a grayscale image, white = full shadow. It may be smaller than
        /// the canvas (at most `Engine.Tuning.maskLongSide` on its long side): stretch it over the cutout's frame, as
        /// `Compositor` does.
        public let mask: CGImage
        /// The canvas size in pixels: the cutout's.
        public let width: Int, height: Int
        public let light: Light
        public let lift: Float, darkness: Float
        /// Time the render took (shape upload on the first light of a subject, Metal, and the mask), milliseconds.
        public let milliseconds: Double

        /// True when the shadow came out blank (for example a light right above a flat product).
        public var isEmpty: Bool { ((mask.dataProvider?.data as Data?)?.max() ?? 0) == 0 }

        /// The finished picture: backdrop, this shadow, then `cutout` (the subject's cutout, or any image of the same frame).
        public func composite(with cutout: CGImage, style: Style = .white) -> CGImage? {
            Compositor.composite(cutout: cutout, shadow: mask, style: style)
        }

        /// The shadow alone as a transparent image at the canvas size (see `Compositor.shadowLayer`).
        public func layer(color: SIMD3<Float> = .zero, opacity: Float = 1) -> CGImage? {
            Compositor.shadowLayer(mask, width: width, height: height, color: color, opacity: opacity)
        }
    }

    /// `.preview` renders with fewer steps and at a lower resolution, for live feedback while a control is dragged.
    nonisolated public enum Quality: Sendable {
        case full, preview
    }

    /// The 3D shadow engine. Load it once and keep it (loading the model takes a moment, and the first load on a device
    /// also compiles it for the Neural Engine, a few seconds). It is an actor: it works off the main thread and does
    /// one job at a time, so calls from anywhere are safe.
    ///
    ///     let engine = try await Shadow3D.Engine.load()
    ///     let subject = try await engine.prepare(cutout)            // once per cutout, about 35 ms on an iPhone
    ///     let shadow = try await engine.shadow(for: subject, light: subject.autoLight)   // per light, 30-110 ms
    ///     let picture = shadow.composite(with: subject.cutout)
    ///
    /// The model, `ShadowShape.mlpackage` in this folder, must be in the app target (Xcode compiles it into
    /// `ShadowShape.mlmodelc` in the bundle), or pass `modelURL`.
    public actor Engine {
        /// Fine-tuning of the renderer: the defaults are fitted to Pixelcut's shadows. See `OnDeviceShadow.Settings`.
        public typealias Tuning = OnDeviceShadow.Settings

        private let core: OnDeviceShadow

        /// Loads the model synchronously: blocks the calling thread, so prefer `load(modelURL:computeUnits:)`.
        /// `modelURL`: a compiled model (.mlmodelc) or a package (.mlpackage, compiled on the spot); nil looks for
        /// ShadowShape in the app bundle. `computeUnits`: nil = all (the Neural Engine) on a device and CPU only in the
        /// Simulator, whose GPU path gives empty maps for this model. If a path gives maps that cannot be right, the
        /// engine moves down to Neural Engine + CPU, then CPU only, by itself.
        public init(modelURL: URL? = nil, computeUnits: MLComputeUnits? = nil) throws {
            guard let url = modelURL ?? Self.bundledModelURL() else { throw Failure.modelNotFound }
            #if targetEnvironment(simulator)
            let units = computeUnits ?? .cpuOnly
            #else
            let units = computeUnits ?? .all
            #endif
            core = try OnDeviceShadow(modelURL: url, computeUnits: units)
        }

        /// Loads the model off the calling thread.
        public static func load(modelURL: URL? = nil, computeUnits: MLComputeUnits? = nil) async throws -> Engine {
            try await Task.detached(priority: .userInitiated) {
                try Engine(modelURL: modelURL, computeUnits: computeUnits)
            }.value
        }

        /// Where the bundled model is: ShadowShape.mlmodelc (or an uncompiled ShadowShape.mlpackage) in `bundle`, the
        /// main bundle or the bundle this code is in.
        public static func bundledModelURL(in bundle: Bundle? = nil) -> URL? {
            let bundles = [bundle, Bundle.main, Bundle(for: BundleToken.self)].compactMap { $0 }
            for ext in ["mlmodelc", "mlpackage"] {
                for b in bundles {
                    if let url = b.url(forResource: "ShadowShape", withExtension: ext) { return url }
                }
            }
            return nil
        }

        // MARK: Settings and state

        /// The renderer's tuning (shadow length, flattening, softness, contact shadow, mask size, ...).
        public var tuning: Tuning { core.settings }

        /// Changes the tuning; shadows rendered afterwards use it. `prepare` again if you change `pitchScale` or `margin`.
        public func setTuning(_ tuning: Tuning) { core.settings = tuning }

        /// The compute units the model runs on now (see `init`).
        public var computeUnits: MLComputeUnits { core.computeUnits }

        /// What the last `prepare` saw (the model's output range on each compute unit tried), for logs.
        public var diagnostics: String { core.lastDiagnostics }

        /// GPU time of the last shadow render, milliseconds.
        public var lastGPUMilliseconds: Double { core.renderer.lastGPUTimeMs }

        // MARK: Work

        /// Reads the cutout's 3D shape with the model (once per cutout). `cutout`: any image whose alpha is the subject,
        /// standing in its frame; the shadow will cover that frame, so leave room for it (`Images.padded`). Throws
        /// `Failure.emptyCutout` if nothing is opaque.
        public func prepare(_ cutout: CGImage) throws -> Subject {
            let prepared = try core.prepare(cutout: cutout)
            return Subject(cutout: cutout, cameraPitchDegrees: prepared.pitchDegrees,
                           lightEstimate: LightEstimate.estimate(from: cutout), prepared: prepared)
        }

        /// Renders the subject's shadow for one light. `lift` raises the product off the floor, as a fraction of its
        /// height (0 = standing). `darkness` above 1 deepens the shadow, below 1 lightens it (1 = as fitted to Pixelcut).
        public func shadow(for subject: Subject, light: Light, lift: Float = 0, darkness: Float = 1,
                           quality: Quality = .full) throws -> Shadow {
            let start = Date()
            let l = light.clamped
            let mask = try core.shadowMask(subject.prepared, light: l, lift: max(0, lift), darkness: max(darkness, 0.01),
                                           preview: quality == .preview)
            return Shadow(mask: mask, width: subject.cutout.width, height: subject.cutout.height, light: l,
                          lift: max(0, lift), darkness: darkness, milliseconds: Date().timeIntervalSince(start) * 1000)
        }

        /// `prepare` and `shadow` in one call, for a single light. `light` nil = the `.auto` preset.
        public func shadow(for cutout: CGImage, light: Light? = nil, lift: Float = 0, darkness: Float = 1) throws -> Shadow {
            let subject = try prepare(cutout)
            return try shadow(for: subject, light: light ?? subject.autoLight, lift: lift, darkness: darkness)
        }
    }

    nonisolated final class BundleToken {}
}
