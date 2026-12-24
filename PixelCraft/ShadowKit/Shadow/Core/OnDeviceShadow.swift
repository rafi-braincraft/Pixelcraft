//
//  OnDeviceShadow.swift
//  ShadowKit
//

import Accelerate
import CoreGraphics
import CoreML
import Foundation
import simd

extension Shadow3D {
    /// The whole on-device 3D shadow: cut-out -> shape model (Core ML) -> slab -> `SlabShadowRenderer` (Metal).
    /// A Swift port of `OnDeviceShape/bench_slab.py` (Generative-Shadow-3D, branch pixelcut-match), which is what was
    /// scored against Pixelcut. `prepare` runs the model once per photo; `shadow` renders one light setting.
    nonisolated public final class OnDeviceShadow: @unchecked Sendable {
        nonisolated public struct Settings: Sendable {
            /// Field of view assumed for the photo, degrees (the model sees only the picture).
            public var fieldOfView: Float = 35
            /// Blender light size for Pixelcut size 0 and size 1 (light 8 away from a product 2 across): each light
            /// point's own blur. Size 1 = 16 was fitted on Pixelcut's outputs at several sizes, with `spread1`.
            public var lightSize0: Float = 3, lightSize1: Float = 16
            /// How far the area light's points spread (`SmoothParameters.sampleSpread`) at Pixelcut size 1, world units;
            /// it grows as size^spreadExponent, so size 0 is a single point, as before. Fitted on Pixelcut's outputs for
            /// 5 products at sizes 0 to 1 (ShadowModelTests/pixelcut_api/blur_v1).
            public var spread1: Float = 4, spreadExponent: Float = 1.5
            /// Scale on Pixelcut's y for lights in front (y < 0). 1 uses the light as Pixelcut gives it: fitted on its outputs
            /// for the ShadowLab samples and the 30-product test set together with `flatten` (ShadowNet's server used 0.5).
            public var frontScale: Float = 1
            /// Shadow length: the light's distance from straight overhead is scaled by this before the elevation is
            /// worked out (theta = atan(lengthScale * |xy| / z)); below 1 gives shorter shadows.
            public var lengthScale: Float = 1
            /// Shadow length for lights in front (y < 0) only: the front part of the light's offset is scaled by this when
            /// the elevation is worked out, not the direction, so the shadow behind the product gets shorter. 0.8 was
            /// fitted on Pixelcut's outputs together with `flatten`, `pitchScale` and the contact shadow's lean.
            public var frontLength: Float = 0.8
            /// Vertical squeeze of the shadow toward the product's base row in the picture (1 = none). Pixelcut's floor reads
            /// as seen from a lower camera than the shape model's estimate, so its shadows behind and in front of a product
            /// are shorter on screen; 0.9 was fitted on its outputs with `pitchScale` 0.75 (ShadowNet's server uses 0.8).
            public var flatten: Float = 0.9
            /// Scale on the shape model's camera pitch before the shape is built from its foot points (1 = as estimated).
            /// Pixelcut's shadows look as seen from a lower camera than the model estimates; 0.75 was fitted on its outputs.
            public var pitchScale: Float = 0.75
            /// Render field as a multiple of the model's square, so long shadows fit.
            public var margin: Float = 2
            public var samplesPerSide = 4, steps = 64
            /// Render size of the field, texels.
            public var renderSize = 768
            /// Lighter settings while a control is being dragged.
            public var previewSamplesPerSide = 3, previewSteps = 40, previewRenderSize = 320
            /// Extra opacity on the rendered darkness (the smooth renderer's darkness is already toned).
            public var gain: Float = 1
            /// The classical smooth renderer (hard shadow + PCSS blur + contact shadow + fade). false: the stochastic
            /// area-light renderer, which then needs `gain` about 0.55.
            public var smooth = true
            public var smoothParameters = SlabShadowRenderer.SmoothParameters()
            /// Smoothing of the shape's front and back depth for the smooth renderer, in shape texels (0 = none). 4 evens
            /// out the model's column-to-column depth wobble (wavy shadow edges) at no cost to the match with Pixelcut.
            public var depthSmoothing: Float = 4
            /// Long side of the mask `shadowMask` returns; the compositor stretches it to the canvas.
            public var maskLongSide = 1024
            /// Gaussian blur of the rendered field, in field texels (for the stochastic renderer's sampling noise).
            public var blurSigma: Float = 0
            public init() {}
        }

        /// One photo, ready for any number of light settings.
        nonisolated public struct Prepared: Sendable {
            public let shape: SlabShape
            /// Height of the product in the shape's world units (its largest side is 2), for `lift`.
            public let productHeight: Float
            /// The canvas square the render field covers: origin and side, in canvas pixels; and the canvas size.
            public let fieldOrigin: SIMD2<Float>, fieldSide: Float, canvasSize: SIMD2<Int>
            public let pitchDegrees: Float
            /// The product's lowest opaque row in canvas pixels (the line `flatten` squeezes toward).
            public let baseRow: Float
            let id = UUID()
        }

        public var settings = Settings()
        private var loadedID: UUID?
        public private(set) var model: MLModel
        public let renderer: SlabShadowRenderer
        private let compiledURL: URL
        /// The compute units the model runs on now. Starts as asked; moves down (Neural Engine + CPU, then CPU only) when a path
        /// gives maps that can't be right: empty, NaN, or far out of range. Seen on an iPhone 16e (Neural Engine:
        /// values in the hundreds) and in the Simulator (GPU: all zeros); the CPU path is right everywhere tested.
        public private(set) var computeUnits: MLComputeUnits
        /// What the last `prepare` saw (map range, compute units), for logs.
        public private(set) var lastDiagnostics = ""
        static let inputSize = 392
        static let mean: [Float] = [0.485, 0.456, 0.406], std: [Float] = [0.229, 0.224, 0.225]

        /// `modelURL`: a compiled model (.mlmodelc) or a package (.mlpackage, compiled on first use).
        public init(modelURL: URL, renderer: SlabShadowRenderer? = nil, computeUnits: MLComputeUnits = .all) throws {
            let url = modelURL.pathExtension == "mlmodelc" ? modelURL : try MLModel.compileModel(at: modelURL)
            let cfg = MLModelConfiguration(); cfg.computeUnits = computeUnits
            model = try MLModel(contentsOf: url, configuration: cfg)
            compiledURL = url
            self.computeUnits = computeUnits
            self.renderer = try renderer ?? SlabShadowRenderer()
        }

        // MARK: - Once per photo

        public func prepare(cutout: CGImage) throws -> Prepared {
            let S = Self.inputSize
            let W = cutout.width, H = cutout.height
            let src = Images.premultipliedBytes(of: cutout).bytes
            // the product's bounding box, centred in a square at 70% fill (as in training: shape_data.cutout_input)
            var x0 = W, x1 = -1, y0 = H, y1 = -1
            for y in 0..<H { for x in 0..<W where src[(y * W + x) * 4 + 3] > 127 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
            guard x1 >= x0, y1 >= y0 else { throw Failure.emptyCutout }
            let side = Float(max(x1 - x0 + 1, y1 - y0 + 1)) / 0.7
            let cx = Float(x0 + x1 + 1) / 2, cy = Float(y0 + y1 + 1) / 2
            let sx0 = cx - side / 2, sy0 = cy - side / 2
            // resample the square (bilinear on premultiplied colour) onto grey 0.5
            let input = try MLMultiArray(shape: [1, 3, NSNumber(value: S), NSNumber(value: S)], dataType: .float32)
            let ptr = input.dataPointer.assumingMemoryBound(to: Float.self)
            var alpha = [Float](repeating: 0, count: S * S)
            func texel(_ x: Int, _ y: Int) -> SIMD4<Float> {
                guard x >= 0, y >= 0, x < W, y < H else { return .zero }
                let i = (y * W + x) * 4
                let r = Float(src[i]), g = Float(src[i + 1]), b = Float(src[i + 2]), al = Float(src[i + 3])
                return SIMD4<Float>(r, g, b, al) / 255
            }
            for v in 0..<S {
                for u in 0..<S {
                    let fx = sx0 + (Float(u) + 0.5) / Float(S) * side - 0.5, fy = sy0 + (Float(v) + 0.5) / Float(S) * side - 0.5
                    let ix = Int(floor(fx)), iy = Int(floor(fy)), wx = fx - floor(fx), wy = fy - floor(fy)
                    var c = texel(ix, iy) * ((1 - wx) * (1 - wy))
                    c += texel(ix + 1, iy) * (wx * (1 - wy))
                    c += texel(ix, iy + 1) * ((1 - wx) * wy)
                    c += texel(ix + 1, iy + 1) * (wx * wy)
                    let a = c.w
                    alpha[v * S + u] = a
                    for ch in 0..<3 {
                        let rgb = c[ch] + 0.5 * (1 - a)                 // premultiplied colour over grey
                        ptr[ch * S * S + v * S + u] = (rgb - Self.mean[ch]) / Self.std[ch]
                    }
                }
            }
            let features = try MLDictionaryFeatureProvider(dictionary: ["image": input])
            func predict() throws -> ([Float], MLMultiArray) {
                let out = try model.prediction(from: features)
                guard let maps = out.featureValue(for: "maps")?.multiArrayValue,
                      let pitchArr = out.featureValue(for: "pitch")?.multiArrayValue else { throw Failure.resourceCreation }
                return (Self.floats(maps), pitchArr)
            }
            /// Largest |value| of all four maps over the product; NaN or infinity gives infinity. Real values are
            /// fractions of the image, well under 2.
            func spread(_ m: [Float]) -> Float {
                var mx: Float = 0
                for k in 0..<4 {
                    for i in 0..<(S * S) where alpha[i] > 0.5 {
                        let v = m[k * S * S + i]
                        if !v.isFinite { return .infinity }
                        mx = max(mx, abs(v))
                    }
                }
                return mx
            }
            let plausible: (Float) -> Bool = { $0 > 1e-4 && $0 < 3 }
            var (m, pitchArr) = try predict()
            var range = spread(m)
            var tried = ["\(Self.name(computeUnits)) \(range)"]
            // Not GPU + CPU: on an iPhone 16e (iOS 27) Core ML's GPU path for this model aborts the app inside MPSGraph.
            var fallbacks: [MLComputeUnits] = [.cpuOnly]
            if #available(iOS 16, macOS 13, *) { fallbacks.insert(.cpuAndNeuralEngine, at: 0) }
            for next in fallbacks where !plausible(range) && Self.rank(next) < Self.rank(computeUnits) {
                let cfg = MLModelConfiguration(); cfg.computeUnits = next
                model = try MLModel(contentsOf: compiledURL, configuration: cfg)
                computeUnits = next
                (m, pitchArr) = try predict()
                range = spread(m)
                tried.append("\(Self.name(next)) \(range)")
            }
            lastDiagnostics = "maps max |value|: " + tried.joined(separator: " -> ")
            guard plausible(range) else { throw Failure.modelOutputInvalid }
            let pitch = min(max((Self.floats(pitchArr).first ?? 10) * settings.pitchScale, 2), 85)
            let (shape, height) = slab(maps: m, alpha: alpha, pitch: pitch)
            let fs = side * settings.margin
            return Prepared(shape: shape, productHeight: height, fieldOrigin: SIMD2(sx0 - side * (settings.margin - 1) / 2, sy0 - side * (settings.margin - 1) / 2),
                            fieldSide: fs, canvasSize: SIMD2(W, H), pitchDegrees: pitch, baseRow: Float(y1) + 0.5)
        }

        /// The array's values in logical order (C order over its shape), whatever its element type and strides. Core ML
        /// often returns 16-bit floats with padded rows (the Neural Engine and the Simulator both do).
        static func rank(_ u: MLComputeUnits) -> Int {
            switch u {
            case .cpuOnly: 0
            case .cpuAndGPU: 1
            case .cpuAndNeuralEngine: 2
            default: 3
            }
        }

        static func name(_ u: MLComputeUnits) -> String {
            switch u {
            case .cpuOnly: "CPU"
            case .cpuAndGPU: "GPU+CPU"
            case .cpuAndNeuralEngine: "ANE+CPU"
            default: "all"
            }
        }

        static func floats(_ a: MLMultiArray) -> [Float] {
            let shape = a.shape.map(\.intValue), strides = a.strides.map(\.intValue)
            let count = shape.reduce(1, *)
            guard count > 0, let last = shape.last, let lastStride = strides.last else { return [] }
            var out = [Float](repeating: 0, count: count)
            let rows = count / last
            var rowBuf = [UInt16](repeating: 0, count: last)
            for r in 0..<rows {
                // memory offset of row r: decompose r over every dimension but the last
                var rem = r, offset = 0
                for d in stride(from: shape.count - 2, through: 0, by: -1) {
                    offset += (rem % shape[d]) * strides[d]; rem /= shape[d]
                }
                switch a.dataType {
                case .float32:
                    let p = a.dataPointer.assumingMemoryBound(to: Float.self)
                    for i in 0..<last { out[r * last + i] = p[offset + i * lastStride] }
                case .double:
                    let p = a.dataPointer.assumingMemoryBound(to: Double.self)
                    for i in 0..<last { out[r * last + i] = Float(p[offset + i * lastStride]) }
                case .float16:
                    let p = a.dataPointer.assumingMemoryBound(to: UInt16.self)
                    for i in 0..<last { rowBuf[i] = p[offset + i * lastStride] }
                    rowBuf.withUnsafeMutableBytes { src in
                        out.withUnsafeMutableBytes { dst in
                            var from = vImage_Buffer(data: src.baseAddress, height: 1, width: vImagePixelCount(last), rowBytes: last * 2)
                            var to = vImage_Buffer(data: dst.baseAddress! + r * last * 4, height: 1, width: vImagePixelCount(last), rowBytes: last * 4)
                            _ = vImageConvert_Planar16FtoPlanarF(&from, &to, 0)
                        }
                    }
                default:
                    for i in 0..<last { out[r * last + i] = a[offset + i * lastStride].floatValue }
                }
            }
            return out
        }

        /// Camera at `pitch` degrees looking at the origin from -y (Blender convention), `dist` away.
        static func lookCamera(pitch: Float, dist: Float) -> simd_float4x4 {
            let p = pitch * .pi / 180
            let pos = SIMD3<Float>(0, -dist * cos(p), dist * sin(p))
            let f = simd_normalize(-pos)
            let r = simd_normalize(simd_cross(f, SIMD3(0, 0, 1))), u = simd_cross(r, f)
            return simd_float4x4(columns: (SIMD4(r, 0), SIMD4(u, 0), SIMD4(-f, 0), SIMD4(pos, 1)))
        }

        /// Model maps (fv, fu, bv, bu) -> front and back camera depths in a padded render field, scaled as the training
        /// renders are (product 2 across, centred on the origin). Same steps as bench_slab.slab().
        func slab(maps m: [Float], alpha: [Float], pitch: Float) -> (SlabShape, Float) {
            let S = Self.inputSize, n = S * S
            let cam = Self.lookCamera(pitch: pitch, dist: 5)
            let o = SIMD3<Float>(cam.columns.3.x, cam.columns.3.y, cam.columns.3.z)
            let R = simd_float3x3(SIMD3(cam.columns.0.x, cam.columns.0.y, cam.columns.0.z),
                                  SIMD3(cam.columns.1.x, cam.columns.1.y, cam.columns.1.z),
                                  SIMD3(cam.columns.2.x, cam.columns.2.y, cam.columns.2.z))
            let t = tan(settings.fieldOfView * .pi / 360)
            func ray(_ u: Float, _ v: Float) -> SIMD3<Float> {
                simd_normalize(R * SIMD3((u / Float(S) * 2 - 1) * t, (1 - v / Float(S) * 2) * t, -1))
            }
            var front = [SIMD3<Float>](repeating: .zero, count: n), back = front
            var valid = [Bool](repeating: false, count: n)
            for v in 0..<S {
                for u in 0..<S {
                    let i = v * S + u
                    guard alpha[i] > 0.5 else { continue }
                    let pu = Float(u) + 0.5, pv = Float(v) + 0.5
                    let dp = ray(pu, pv)
                    var pts: [SIMD3<Float>?] = []
                    for k in [0, 2] {
                        let dq = ray(pu + m[(k + 1) * n + i] * Float(S), pv + m[k * n + i] * Float(S))
                        guard dq.z < -1e-4 else { pts.append(nil); continue }
                        let tq = min(-o.z / dq.z, 1e3)
                        let G = o + dq * tq
                        let dxy = SIMD2(dp.x, dp.y), gxy = SIMD2(G.x - o.x, G.y - o.y)
                        let s = simd_dot(gxy, dxy) / max(simd_dot(dxy, dxy), 1e-8)
                        pts.append(s > 0 ? o + dp * s : nil)
                    }
                    guard let f = pts[0] else { continue }
                    front[i] = f; back[i] = pts[1] ?? f; valid[i] = true
                }
            }
            var lo = SIMD3<Float>(repeating: .infinity), hi = SIMD3<Float>(repeating: -.infinity)
            for i in 0..<n where valid[i] { lo = simd_min(lo, simd_min(front[i], back[i])); hi = simd_max(hi, simd_max(front[i], back[i])) }
            let ext = hi - lo, k = 2 / max(ext.x, max(ext.y, max(ext.z, 1e-6)))
            let shift = SIMD3<Float>(-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, 0)
            var cam2 = cam; cam2.columns.3 = SIMD4((o + shift) * k, 1)
            let w2c = cam2.inverse
            func depth(_ X: SIMD3<Float>) -> Float { -(w2c * SIMD4((X + shift) * k, 1)).z }
            let R2 = Int(Float(S) * settings.margin), pad = (R2 - S) / 2
            var fd = [Float](repeating: 0, count: R2 * R2), bd = fd, mk = fd
            for v in 0..<S {
                for u in 0..<S where valid[v * S + u] {
                    let i = v * S + u, j = (v + pad) * R2 + u + pad
                    let a = depth(front[i]), b = depth(back[i])
                    fd[j] = a; bd[j] = max(a, b); mk[j] = 1
                }
            }
            let fov2 = 2 * atan(settings.margin * t)
            return (SlabShape(resolution: R2, front: fd, back: bd, mask: mk, camera: cam2, fieldOfView: fov2), ext.z * k)
        }

        // MARK: - Per light setting

        /// World position and edge length of the area light for a Pixelcut light setting.
        public func lightGeometry(_ L: Light) -> (SIMD3<Float>, Float) {
            let y = L.y < 0 ? L.y * settings.frontScale : L.y
            let phi = atan2(y, L.x)
            let yl = L.y < 0 ? y * settings.frontLength : y
            let theta = min(Float.pi / 3, atan2(settings.lengthScale * (L.x * L.x + yl * yl).squareRoot(), max(L.z, 1e-6)))
            return (SIMD3(8 * sin(theta) * cos(phi), 8 * sin(theta) * sin(phi), 8 * cos(theta)),
                    settings.lightSize0 + (settings.lightSize1 - settings.lightSize0) * L.size)
        }

        /// The shadow for one light, as darkness 0...1 over the render field (`renderSize` square, row 0 at the top).
        /// The field covers the canvas square `fieldOrigin`, `fieldSide` of `prepared`.
        /// `lift` raises the product above the floor as a fraction of its height. `preview` uses the lighter settings.
        public func shadowField(_ prepared: Prepared, light: Light, lift: Float = 0, preview: Bool = false) throws -> [Float] {
            if loadedID != prepared.id || renderer.depthSmoothing != settings.depthSmoothing {
                renderer.depthSmoothing = settings.depthSmoothing
                try renderer.setShape(prepared.shape); loadedID = prepared.id
            }
            let (pos, size) = lightGeometry(light)
            if settings.smooth {
                var sp = settings.smoothParameters
                if preview { sp.steps = 64; sp.contactSteps = 8 }
                sp.sampleSpread = settings.spread1 * pow(min(max(light.size, 0), 1), settings.spreadExponent)
                let tex = try renderer.renderSmooth(lightPosition: pos, lightSize: size,
                                                    outSize: preview ? settings.previewRenderSize : settings.renderSize,
                                                    parameters: sp, lift: max(0, lift) * prepared.productHeight)
                return SlabShadowRenderer.values(of: tex)
            }
            let tex = try renderer.render(lightPosition: pos, lightSize: size,
                                          outSize: preview ? settings.previewRenderSize : settings.renderSize,
                                          samplesPerSide: preview ? settings.previewSamplesPerSide : settings.samplesPerSide,
                                          steps: preview ? settings.previewSteps : settings.steps,
                                          lift: max(0, lift) * prepared.productHeight)
            return SlabShadowRenderer.values(of: tex)
        }

        /// Separable Gaussian blur of a square float image.
        static func blurred(_ v: [Float], side n: Int, sigma: Float) -> [Float] {
            let r = max(1, Int((sigma * 2.5).rounded(.up)))
            var k = (-r...r).map { exp(-Float($0 * $0) / (2 * sigma * sigma)) }
            let sum = k.reduce(0, +); k = k.map { $0 / sum }
            var src = v, tmp = [Float](repeating: 0, count: v.count), dst = tmp
            src.withUnsafeMutableBytes { s in
                tmp.withUnsafeMutableBytes { t in
                    dst.withUnsafeMutableBytes { d in
                        var a = vImage_Buffer(data: s.baseAddress, height: vImagePixelCount(n), width: vImagePixelCount(n), rowBytes: n * 4)
                        var b = vImage_Buffer(data: t.baseAddress, height: vImagePixelCount(n), width: vImagePixelCount(n), rowBytes: n * 4)
                        var c = vImage_Buffer(data: d.baseAddress, height: vImagePixelCount(n), width: vImagePixelCount(n), rowBytes: n * 4)
                        _ = vImageConvolve_PlanarF(&a, &b, nil, 0, 0, k, 1, UInt32(k.count), 0, vImage_Flags(kvImageEdgeExtend))
                        _ = vImageConvolve_PlanarF(&b, &c, nil, 0, 0, k, UInt32(k.count), 1, 0, vImage_Flags(kvImageEdgeExtend))
                    }
                }
            }
            return dst
        }

        /// The shadow as a grayscale mask over the whole canvas (white = full shadow), at most `maskLongSide` on its long
        /// side, for a compositor to stretch under the cut-out. `darkness` above 1 deepens it as 1 - (1 - a)^darkness.
        public func shadowMask(_ prepared: Prepared, light: Light, lift: Float = 0, darkness: Float = 1,
                               preview: Bool = false) throws -> CGImage {
            var field = try shadowField(prepared, light: light, lift: lift, preview: preview)
            let F = Int(Double(field.count).squareRoot())
            if settings.blurSigma > 0 { field = Self.blurred(field, side: F, sigma: settings.blurSigma) }
            let W = Float(prepared.canvasSize.x), H = Float(prepared.canvasSize.y)
            let scale = Float(settings.maskLongSide) / max(W, H)
            let mw = max(1, Int((W * min(scale, 1)).rounded())), mh = max(1, Int((H * min(scale, 1)).rounded()))
            let k = Float(F) / prepared.fieldSide
            let squeeze = 1 / min(max(settings.flatten, 0.1), 1), base = prepared.baseRow
            var bytes = [UInt8](repeating: 0, count: mw * mh)
            for y in 0..<mh {
                let cy = base + ((Float(y) + 0.5) * H / Float(mh) - base) * squeeze
                let fy = (cy - prepared.fieldOrigin.y) * k - 0.5
                let iy = Int(floor(fy)), wy = fy - floor(fy)
                guard iy >= 0, iy + 1 < F else { continue }
                for x in 0..<mw {
                    let cx = (Float(x) + 0.5) * W / Float(mw)
                    let fx = (cx - prepared.fieldOrigin.x) * k - 0.5
                    let ix = Int(floor(fx)), wx = fx - floor(fx)
                    guard ix >= 0, ix + 1 < F else { continue }
                    let top = field[iy * F + ix] * (1 - wx) + field[iy * F + ix + 1] * wx
                    let bottom = field[(iy + 1) * F + ix] * (1 - wx) + field[(iy + 1) * F + ix + 1] * wx
                    var v = min(1, max(0, (top * (1 - wy) + bottom * wy) * settings.gain))
                    if darkness != 1 { v = 1 - pow(1 - v, darkness) }
                    bytes[y * mw + x] = UInt8((v * 255).rounded())
                }
            }
            let provider = CGDataProvider(data: Data(bytes) as CFData)!
            guard let image = CGImage(width: mw, height: mh, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: mw,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0),
                                      provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
            else { throw Failure.resourceCreation }
            return image
        }
    }
}
