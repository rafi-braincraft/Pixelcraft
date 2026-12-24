//
//  Light.swift
//  ShadowKit
//

import CoreGraphics
import Foundation
import simd

extension Shadow3D {
    /// Where the light is and how soft it is, in the same terms as Pixelcut's shadow API (`light_source.position x, y,
    /// z` and `size`), which the renderer was fitted to.
    ///
    /// Seen from above the floor, with the product at the centre and the camera at the bottom: `x` is left (-1) to right
    /// (+1), `y` is toward the camera (-1) to away from it (+1), and `z` is the light's height (0...2, higher = shorter
    /// shadow). The shadow falls away from the light. `size` is the light's size (0 = crisp, 1 = very soft).
    nonisolated public struct Light: Equatable, Hashable, Sendable, Codable {
        public var x: Float, y: Float, z: Float, size: Float

        public init(x: Float, y: Float, z: Float = 0.7, size: Float = 0) {
            self.x = x; self.y = y; self.z = z; self.size = size
        }

        /// Front left, a little above the product: Pixelcut's default light. Its shadow falls to the right.
        public static let standard = Light(x: -0.3, y: -0.6, z: 0.7, size: 0)

        /// The values clamped to their ranges (x, y -1...1; z 0...2; size 0...1). The engine clamps them too.
        public var clamped: Light {
            Light(x: min(max(x, -1), 1), y: min(max(y, -1), 1), z: min(max(z, 0), 2), size: min(max(size, 0), 1))
        }

        // MARK: Light pad

        /// A light from a point on a top-down light pad, as in a UI where the user drags a sun around the product:
        /// x right, +y down the screen = toward the camera. So `pad (x, y)` is the light `(x, -y)`.
        public init(pad: SIMD2<Float>, height: Float = 0.7, size: Float = 0) {
            self.init(x: pad.x, y: -pad.y, z: height, size: size)
        }

        /// The light's point on a top-down light pad (see `init(pad:height:size:)`).
        public var pad: SIMD2<Float> { SIMD2(x, -y) }

        // MARK: Presets

        /// Quick picks. As in Pixelcut's sheet, the name says where the shadow falls: `.left` lights from the right.
        nonisolated public enum Preset: String, CaseIterable, Sendable, Codable {
            /// From the cutout's own shading (`LightEstimate`), else a front-left light.
            case auto
            case left, overhead, right

            /// The preset's point on the light pad; `.auto` needs the cutout's estimate.
            public func pad(estimate: LightEstimate?) -> SIMD2<Float> {
                switch self {
                case .auto: estimate?.padPosition ?? SIMD2(-1, 0.3)
                case .left: SIMD2(1, 0.3)
                case .overhead: SIMD2(0, 0)
                case .right: SIMD2(-1, 0.3)
                }
            }
        }

        /// A preset light. `estimate` is used by `.auto` (see `Subject.lightEstimate` or `LightEstimate.estimate(from:)`).
        public static func preset(_ preset: Preset, estimate: LightEstimate? = nil, height: Float = 0.7,
                                  size: Float = 0) -> Light {
            Light(pad: preset.pad(estimate: estimate), height: height, size: size)
        }

        /// The `.auto` light for a cutout: from its shading, without the shadow model (a few milliseconds on the CPU).
        public static func auto(for cutout: CGImage, height: Float = 0.7, size: Float = 0) -> Light {
            preset(.auto, estimate: LightEstimate.estimate(from: cutout), height: height, size: size)
        }
    }
}
