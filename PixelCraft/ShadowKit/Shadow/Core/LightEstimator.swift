//
//  LightEstimator.swift
//  ShadowKit
//

import CoreGraphics
import simd

extension Shadow3D {
    /// Dominant light direction estimated from the cutout's own shading (the "Auto" preset).
    ///
    /// At the occluding contour the surface normal lies in the image plane and equals the outward
    /// normal of the silhouette. Assuming Lambertian shading, the brightness just inside the contour
    /// is I = A*nx + B*ny + C, where (A, B) is the projected light direction and C the ambient term.
    /// A least-squares fit over all contour pixels gives (A, B). This is a classic lighting-
    /// consistency technique: cheap, needs no model, and right about the left/right side for
    /// typical product and portrait photos. Front/back cannot be observed, so the pad position puts
    /// the light in front of the subject (camera side), as photographers usually do.
    nonisolated public struct LightEstimate: Equatable, Sendable {
        /// Unit vector in the image plane, x right, y up: where the light comes from.
        public var direction: SIMD2<Float>
        /// |(A, B)| / C. Below about 0.04 the lighting is effectively flat.
        public var strength: Float
        public var samples: Int

        /// Suggested light-pad position (`Light.pad`: a top-down view of the floor, +y toward the camera).
        public var padPosition: SIMD2<Float> {
            guard strength >= 0.04 else { return SIMD2(0, 0.35) }
            let r: Float = 0.9 - 0.4 * max(0, direction.y)
            return simd_normalize(SIMD2(direction.x, 0.9)) * r
        }

        /// Estimates the light from a cutout's own shading, on the CPU (a few milliseconds). Nil for an empty cutout or
        /// one too small to tell.
        public static func estimate(from image: CGImage) -> LightEstimate? {
            let (rgba, w, h) = Images.premultipliedBytes(of: image)
            var minY = Int.max, maxY = -1
            for y in 0..<h {
                for x in 0..<w where rgba[(y * w + x) * 4 + 3] > 127 {
                    minY = min(minY, y); maxY = max(maxY, y)
                    break
                }
            }
            guard maxY >= 0 else { return nil }
            let groundY = Float(maxY + 1)
            return LightEstimator.estimate(rgba: rgba, width: w, height: h, groundY: groundY,
                                           objectHeight: max(groundY - Float(minY), 1))
        }
    }

    nonisolated enum LightEstimator {
        /// `groundY`: the bottom edge of the subject's lowest opaque row; `objectHeight`: from there to its top row.
        static func estimate(rgba: [UInt8], width w: Int, height h: Int, groundY: Float, objectHeight: Float) -> LightEstimate? {
            guard w > 6, h > 6 else { return nil }
            var m = [Double](repeating: 0, count: 9)
            var b = [Double](repeating: 0, count: 3)
            var n = 0
            let yEnd = min(h - 2, Int(groundY - 0.04 * objectHeight))   // skip the contact / crop line
            guard yEnd > 2 else { return nil }

            rgba.withUnsafeBufferPointer { px in
                @inline(__always) func a(_ x: Int, _ y: Int) -> Float { Float(px[(y * w + x) * 4 + 3]) * (1 / 255) }
                for y in 2..<yEnd {
                    for x in 2..<(w - 2) {
                        guard px[(y * w + x) * 4 + 3] > 127 else { continue }
                        let isBoundary = px[(y * w + x + 1) * 4 + 3] <= 127 || px[(y * w + x - 1) * 4 + 3] <= 127
                            || px[((y + 1) * w + x) * 4 + 3] <= 127 || px[((y - 1) * w + x) * 4 + 3] <= 127
                        guard isBoundary else { continue }

                        let gx = (a(x + 1, y - 1) + 2 * a(x + 1, y) + a(x + 1, y + 1))
                               - (a(x - 1, y - 1) + 2 * a(x - 1, y) + a(x - 1, y + 1))
                        let gy = (a(x - 1, y + 1) + 2 * a(x, y + 1) + a(x + 1, y + 1))
                               - (a(x - 1, y - 1) + 2 * a(x, y - 1) + a(x + 1, y - 1))
                        let len = (gx * gx + gy * gy).squareRoot()
                        guard len > 1e-3 else { continue }
                        let nx = -gx / len, ny = -gy / len            // outward normal, y down

                        let sx = Int((Float(x) - nx * 3).rounded()), sy = Int((Float(y) - ny * 3).rounded())
                        guard sx >= 0, sy >= 0, sx < w, sy < h else { continue }
                        let i = (sy * w + sx) * 4
                        let sa = Float(px[i + 3])
                        guard sa > 200 else { continue }
                        let lum = (0.2126 * Float(px[i]) + 0.7152 * Float(px[i + 1]) + 0.0722 * Float(px[i + 2])) / sa

                        let v = [Double(nx), Double(-ny), 1.0]       // y up
                        for r in 0..<3 {
                            for c in 0..<3 { m[r * 3 + c] += v[r] * v[c] }
                            b[r] += v[r] * Double(lum)
                        }
                        n += 1
                    }
                }
            }
            guard n >= 30, let s = solve3(m, b) else { return nil }
            let dir = SIMD2<Float>(Float(s[0]), Float(s[1]))
            let mag = simd_length(dir)
            guard mag > 1e-6 else { return LightEstimate(direction: SIMD2(0, 1), strength: 0, samples: n) }
            return LightEstimate(direction: dir / mag, strength: mag / max(Float(s[2]), 1e-3), samples: n)
        }

        /// Solves the 3x3 system m * x = b (row-major) with Cramer's rule.
        private static func solve3(_ m: [Double], _ b: [Double]) -> [Double]? {
            func det(_ a: [Double]) -> Double {
                a[0] * (a[4] * a[8] - a[5] * a[7]) - a[1] * (a[3] * a[8] - a[5] * a[6]) + a[2] * (a[3] * a[7] - a[4] * a[6])
            }
            let d = det(m)
            guard abs(d) > 1e-12 else { return nil }
            return (0..<3).map { col in
                var mc = m
                for r in 0..<3 { mc[r * 3 + col] = b[r] }
                return det(mc) / d
            }
        }
    }
}
