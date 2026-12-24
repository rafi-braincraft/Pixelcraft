//
//  SlabShadowRenderer.swift
//  ShadowKit
//

import Accelerate
import Foundation
import Metal
import simd

extension Shadow3D {
    /// A product's shape as the on-device shape model gives it: per pixel of a square view, the camera depth of the first
    /// (front) and the last (back) surface along the pixel's ray, and whether the product covers the pixel. The floor is
    /// the plane z = 0 of the world the camera matrix lives in.
    nonisolated public struct SlabShape: Sendable {
        public var resolution: Int
        /// Camera depths (distance along the view axis), row 0 at the top; 0 where the product is absent.
        public var front: [Float]
        public var back: [Float]
        /// 1 where the product covers the pixel, else 0.
        public var mask: [Float]
        /// Camera-to-world matrix, Blender convention (the camera looks down its -Z axis, +Y up).
        public var camera: simd_float4x4
        /// Vertical (= horizontal) field of view of the square view, in radians.
        public var fieldOfView: Float

        public init(resolution: Int, front: [Float], back: [Float], mask: [Float], camera: simd_float4x4, fieldOfView: Float) {
            self.resolution = resolution
            self.front = front
            self.back = back
            self.mask = mask
            self.camera = camera
            self.fieldOfView = fieldOfView
        }
    }

    /// Shadow of a `SlabShape` on the floor under a square area light: each floor pixel marches toward points spread over
    /// the light, and a point is in shadow where it projects onto the product between the front and back depth. This is
    /// the Metal version of `OnDeviceShape/slab_render.py` (Generative-Shadow-3D, branch pixelcut-match), which matches
    /// Blender Cycles' shadows at 0.82 IoU given the exact shape.
    nonisolated public final class SlabShadowRenderer: @unchecked Sendable {
        public let device: MTLDevice
        private let queue: MTLCommandQueue
        private let pso: MTLComputePipelineState
        private let hardPSO: MTLComputePipelineState, softPSO: MTLComputePipelineState
        private var shape: SlabShape?
        private var depthTexture: MTLTexture?          // rgba32Float: front, back, mask (the stochastic renderer)
        /// For `renderSmooth`: rgba16Float, ((front - base) x mask, (back - base) x mask, mask), so it can be read with
        /// bilinear filtering: the product's outline becomes the mask's 0.5 line, smooth instead of square steps.
        private var smoothDepthTexture: MTLTexture?
        private var smoothDepthBase: Float = 0
        /// Smoothing of the front and back depth before the smooth renderer uses them, in shape texels (Gaussian sigma,
        /// inside the product only). Evens out column-to-column wobble in the model's depth, which otherwise shows as
        /// a wavy shadow edge. Applied by `setShape`.
        public var depthSmoothing: Float = 0

        /// GPU time of the most recent render, in milliseconds.
        public private(set) var lastGPUTimeMs: Double = 0

        public init(device: MTLDevice? = MTLCreateSystemDefaultDevice()) throws {
            guard let device, let queue = device.makeCommandQueue() else { throw Failure.noMetalDevice }
            self.device = device
            self.queue = queue
            let library: MTLLibrary
            do {
                library = try device.makeLibrary(source: Shadow3D.slabShadowMetalSource, options: nil)
            } catch {
                throw Failure.shaderCompilation(String(describing: error))
            }
            func pipeline(_ name: String) throws -> MTLComputePipelineState {
                guard let fn = library.makeFunction(name: name) else { throw Failure.shaderCompilation("missing \(name)") }
                return try device.makeComputePipelineState(function: fn)
            }
            pso = try pipeline("slabShadow")
            hardPSO = try pipeline("slabHard")
            softPSO = try pipeline("slabSoft")
        }

        /// Uploads a shape. Call once per photo; lights can then change freely.
        public func setShape(_ s: SlabShape) throws {
            let n = s.resolution * s.resolution
            guard s.resolution > 0, s.front.count == n, s.back.count == n, s.mask.count == n else { throw Failure.resourceCreation }
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba32Float, width: s.resolution, height: s.resolution, mipmapped: false)
            d.usage = [.shaderRead]
            d.storageMode = .shared
            guard let t = device.makeTexture(descriptor: d) else { throw Failure.resourceCreation }
            var texels = [Float](repeating: 0, count: n * 4)
            for i in 0..<n {
                texels[i * 4] = s.front[i]
                texels[i * 4 + 1] = max(s.back[i], s.front[i])
                texels[i * 4 + 2] = s.mask[i]
            }
            texels.withUnsafeBytes {
                t.replace(region: MTLRegionMake2D(0, 0, s.resolution, s.resolution), mipmapLevel: 0,
                          withBytes: $0.baseAddress!, bytesPerRow: s.resolution * 16)
            }
            depthTexture = t
            // the smooth renderer's copy: optionally smoothed inside the product, premultiplied by the mask
            let R = s.resolution
            var front = s.front, back = zip(s.back, s.front).map { max($0, $1) }
            if depthSmoothing > 0 {
                front = Self.smoothedInside(front, mask: s.mask, side: R, sigma: depthSmoothing)
                back = zip(Self.smoothedInside(back, mask: s.mask, side: R, sigma: depthSmoothing), front).map { max($0, $1) }
            }
            var base = Float.infinity
            for i in 0..<n where s.mask[i] > 0.5 { base = min(base, front[i]) }
            base = base.isFinite ? base - 0.25 : 0
            var halfs = [Float16](repeating: 0, count: n * 4)
            for i in 0..<n where s.mask[i] > 0 {
                let m = s.mask[i]
                halfs[i * 4] = Float16((front[i] - base) * m)
                halfs[i * 4 + 1] = Float16((back[i] - base) * m)
                halfs[i * 4 + 2] = Float16(m)
            }
            let d2 = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: R, height: R, mipmapped: false)
            d2.usage = [.shaderRead]
            d2.storageMode = .shared
            guard let t2 = device.makeTexture(descriptor: d2) else { throw Failure.resourceCreation }
            halfs.withUnsafeBytes {
                t2.replace(region: MTLRegionMake2D(0, 0, R, R), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: R * 8)
            }
            smoothDepthTexture = t2
            smoothDepthBase = base
            shape = s
        }

        /// Gaussian smoothing of `v` that only mixes texels inside the mask (normalised convolution); outside is kept.
        static func smoothedInside(_ v: [Float], mask: [Float], side n: Int, sigma: Float) -> [Float] {
            let weighted = zip(v, mask).map { $0 * $1 }
            let num = gaussian(weighted, side: n, sigma: sigma), den = gaussian(mask, side: n, sigma: sigma)
            var out = v
            for i in 0..<v.count where mask[i] > 0.5 && den[i] > 1e-4 { out[i] = num[i] / den[i] }
            return out
        }

        /// Separable Gaussian blur of a square float image (vImage).
        static func gaussian(_ v: [Float], side n: Int, sigma: Float) -> [Float] {
            let r = max(1, Int((sigma * 2.5).rounded(.up)))
            var k = (-r...r).map { exp(-Float($0 * $0) / (2 * sigma * sigma)) }
            let sum = k.reduce(0, +); k = k.map { $0 / sum }
            var src = v, tmp = [Float](repeating: 0, count: v.count), dst = tmp
            src.withUnsafeMutableBytes { a in
                tmp.withUnsafeMutableBytes { b in
                    dst.withUnsafeMutableBytes { c in
                        var A = vImage_Buffer(data: a.baseAddress, height: vImagePixelCount(n), width: vImagePixelCount(n), rowBytes: n * 4)
                        var B = vImage_Buffer(data: b.baseAddress, height: vImagePixelCount(n), width: vImagePixelCount(n), rowBytes: n * 4)
                        var C = vImage_Buffer(data: c.baseAddress, height: vImagePixelCount(n), width: vImagePixelCount(n), rowBytes: n * 4)
                        _ = vImageConvolve_PlanarF(&A, &B, nil, 0, 0, k, 1, UInt32(k.count), 0, vImage_Flags(kvImageBackgroundColorFill))
                        _ = vImageConvolve_PlanarF(&B, &C, nil, 0, 0, k, UInt32(k.count), 1, 0, vImage_Flags(kvImageBackgroundColorFill))
                    }
                }
            }
            return dst
        }

        nonisolated struct Uniforms {
            var camToWorld: simd_float4x4
            var worldToCam: simd_float4x4
            var lightPos: SIMD4<Float>
            var lightAxisA: SIMD4<Float>
            var lightAxisB: SIMD4<Float>
            var tanHalfFov: Float
            var lightSize: Float
            var span: Float
            var thickness: Float
            var outSize: UInt32
            var samplesPerSide: UInt32
            var steps: UInt32
            var pad: UInt32 = 0
        }

        /// The shadow (r32Float, 1 = fully shadowed) seen through the shape's camera at `outSize` x `outSize`.
        /// `lightPosition` is in world space; `lightSize` is the edge length of the square light, which faces the origin.
        /// `samplesPerSide`^2 light samples, `steps` march steps per sample. `lift` raises the product (with the camera,
        /// so the picture stays the same) above the floor, in world units.
        public func render(lightPosition: SIMD3<Float>, lightSize: Float, outSize: Int = 256,
                           samplesPerSide: Int = 4, steps: Int = 64, thickness: Float = 0.02, lift: Float = 0) throws -> MTLTexture {
            guard let s = shape, let depth = depthTexture else { throw Failure.emptyCutout }
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r32Float, width: outSize, height: outSize, mipmapped: false)
            d.usage = [.shaderWrite, .shaderRead]
            d.storageMode = .shared
            guard let out = device.makeTexture(descriptor: d) else { throw Failure.resourceCreation }
            let n = simd_normalize(-lightPosition)
            var a = simd_cross(n, SIMD3<Float>(0, 0, 1))
            a = simd_length(a) < 1e-3 ? SIMD3<Float>(1, 0, 0) : simd_normalize(a)
            let b = simd_cross(n, a)
            var maxBack: Float = 1
            for i in 0..<s.back.count where s.mask[i] > 0.5 { maxBack = max(maxBack, s.back[i]) }
            var camera = s.camera
            camera.columns.3.z += lift
            var u = Uniforms(camToWorld: camera, worldToCam: camera.inverse,
                             lightPos: SIMD4(lightPosition, 0), lightAxisA: SIMD4(a, 0), lightAxisB: SIMD4(b, 0),
                             tanHalfFov: tan(s.fieldOfView / 2), lightSize: lightSize, span: maxBack * 1.5,
                             thickness: thickness, outSize: UInt32(outSize), samplesPerSide: UInt32(samplesPerSide),
                             steps: UInt32(steps))
            guard let cb = queue.makeCommandBuffer(), let enc = cb.makeComputeCommandEncoder() else { throw Failure.resourceCreation }
            enc.setComputePipelineState(pso)
            enc.setTexture(depth, index: 0)
            enc.setTexture(out, index: 1)
            enc.setBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
            let w = pso.threadExecutionWidth, h = max(1, pso.maxTotalThreadsPerThreadgroup / w)
            enc.dispatchThreadgroups(MTLSize(width: (outSize + w - 1) / w, height: (outSize + h - 1) / h, depth: 1),
                                     threadsPerThreadgroup: MTLSize(width: w, height: h, depth: 1))
            enc.endEncoding()
            cb.commit()
            cb.waitUntilCompleted()
            if let e = cb.error { throw Failure.shaderCompilation(String(describing: e)) }
            lastGPUTimeMs = (cb.gpuEndTime - cb.gpuStartTime) * 1000
            return out
        }

        /// Settings of `renderSmooth`. Distances are in the shape's world units (the product's largest side is 2).
        nonisolated public struct SmoothParameters: Sendable {
            /// Shadow darkness right at the blocker (contact) and far from it; it eases from one to the other over
            /// `fadeDistance` of distance between the floor point and the part of the product that blocks the light.
            public var nearDarkness: Float = 1.0, farDarkness: Float = 0.55, fadeDistance: Float = 1.8
            /// Contact shadow: occlusion of the sky by the product within `contactRange` of a floor point, times
            /// `contactStrength`.
            public var contactRange: Float = 0.35, contactStrength: Float = 0.6
            /// How much the contact shadow favours sky directions toward the light: each direction counts with weight
            /// ((1 + cos(angle to the light's direction)) / 2)^contactDirectional, so 0 = even all around the base. This
            /// keeps the contact shadow on the base's shadow side, where Pixelcut's is, instead of all around the product;
            /// 2 was fitted on its outputs.
            public var contactDirectional: Float = 2
            /// Blocker search radius, and the smallest and largest blur radius, in output texels (at 512 px).
            public var searchRadius: Float = 24, minBlurRadius: Float = 2, maxBlurRadius: Float = 48
            /// March steps toward the light (hard shadow) and per contact direction.
            public var steps = 128, contactSteps = 16
            /// Softness on top of the physical penumbra: the blur width is penumbraScale x penumbra + baseBlur (world
            /// units), so even contact edges can be feathered as in Pixelcut's shadows.
            public var penumbraScale: Float = 1, baseBlur: Float = 0
            /// Hard-shadow rays per texel along each axis (2 = 4 rays): anti-aliases the hard edge, so no stair-steps
            /// show where the blur is small.
            public var supersample = 2
            /// Read the shape with bilinear filtering (smooth outline) instead of texel by texel (square steps).
            public var filteredShape = true
            /// More blur taps along the long axis when the blur is much wider one way than the other (a low camera
            /// foreshortens the floor, so the penumbra is wide across and thin up and down): without them the taps sit
            /// far apart along the long axis and show as streaks and steps.
            public var anisotropicTaps = true
            /// Area light from several points: the shadow is rendered from `lightSamples` points (one at the centre, the
            /// rest on a ring of radius `sampleSpread` across the light, in world units) and averaged, each with its own
            /// blur. 0 spread = one point (the default; `OnDeviceShadow` sets it from Pixelcut's light size). A big light
            /// then fans the shadow out over the directions it shines from, keeps it dark next to the product and fades
            /// its far end, as Pixelcut's does.
            public var lightSamples = 7, sampleSpread: Float = 0
            /// Shift of the ring away from the camera (+y) and up (+z), as a share of its radius. Pixelcut's big lights fan
            /// the shadow toward the camera only, as a light that grows backward would; 0.5 back was fitted on its outputs.
            public var sampleBack: Float = 0.5, sampleUp: Float = 0
            /// Hard-shadow rays per texel along each axis for the ring points. Their shadows are blurred by the spread
            /// anyway: 1 (a quarter of the centre's rays) looks and scores the same.
            public var sampleSupersample = 1
            /// March steps of the ring points' hard-shadow rays (the centre uses `steps`).
            public var sampleSteps = 64
            public init() {}
        }

        nonisolated struct SmoothUniforms {
            var camToWorld: simd_float4x4
            var worldToCam: simd_float4x4
            var lightPos: SIMD4<Float>
            var tanHalfFov: Float
            var lightSize: Float
            var span: Float
            var thickness: Float
            var nearDarkness: Float
            var farDarkness: Float
            var fadeDistance: Float
            var contactRange: Float
            var contactStrength: Float
            var searchRadius: Float
            var maxBlurRadius: Float
            var outSize: UInt32
            var steps: UInt32
            var contactSteps: UInt32
            var minBlurRadius: Float
            var penumbraScale: Float
            var baseBlur: Float
            var supersample: UInt32
            var filtered: UInt32
            var depthBase: Float
            var anisoTaps: UInt32
            var accumulate: UInt32 = 0
            var accumWeight: Float = 1
            var finalPass: UInt32 = 1
            var contactDirectional: Float = 0
        }

        /// The shadow by the classical route, smooth and without sampling noise: one hard shadow ray per floor pixel,
        /// which also records how far away the blocking part of the product is; a percentage-closer soft shadow blur
        /// whose radius grows with that distance (the light's penumbra), so contact stays crisp and the far part turns
        /// into a soft gradient; darkness that fades with the distance; and a contact shadow (sky occlusion near the
        /// product). Returns darkness 0...1 (r32Float, `outSize` square), already toned: no extra gain needed.
        public func renderSmooth(lightPosition: SIMD3<Float>, lightSize: Float, outSize: Int = 512,
                                 parameters p: SmoothParameters = SmoothParameters(), thickness: Float = 0.02,
                                 lift: Float = 0) throws -> MTLTexture {
            guard let s = shape, let depth = smoothDepthTexture else { throw Failure.emptyCutout }
            let levels = Int(floor(log2(Double(outSize)))) + 1
            let d1 = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: outSize, height: outSize, mipmapped: true)
            d1.usage = [.shaderWrite, .shaderRead]
            d1.storageMode = .private
            d1.mipmapLevelCount = levels
            let d2 = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r32Float, width: outSize, height: outSize, mipmapped: false)
            d2.usage = [.shaderWrite, .shaderRead]
            d2.storageMode = .shared
            guard let hard = device.makeTexture(descriptor: d1), let out = device.makeTexture(descriptor: d2) else {
                throw Failure.resourceCreation
            }
            var ringHard = hard
            var maxBack: Float = 1
            for i in 0..<s.back.count where s.mask[i] > 0.5 { maxBack = max(maxBack, s.back[i]) }
            var camera = s.camera
            camera.columns.3.z += lift
            var u = SmoothUniforms(camToWorld: camera, worldToCam: camera.inverse, lightPos: SIMD4(lightPosition, 0),
                                   tanHalfFov: tan(s.fieldOfView / 2), lightSize: lightSize, span: maxBack * 1.5,
                                   thickness: thickness, nearDarkness: p.nearDarkness, farDarkness: p.farDarkness,
                                   fadeDistance: p.fadeDistance, contactRange: p.contactRange, contactStrength: p.contactStrength,
                                   searchRadius: p.searchRadius * Float(outSize) / 512, maxBlurRadius: p.maxBlurRadius * Float(outSize) / 512,
                                   outSize: UInt32(outSize), steps: UInt32(p.steps), contactSteps: UInt32(p.contactSteps),
                                   minBlurRadius: p.minBlurRadius * Float(outSize) / 512,
                                   penumbraScale: p.penumbraScale, baseBlur: p.baseBlur, supersample: UInt32(max(1, p.supersample)),
                                   filtered: p.filteredShape ? 1 : 0, depthBase: smoothDepthBase,
                                   anisoTaps: p.anisotropicTaps ? 1 : 0, contactDirectional: p.contactDirectional)
            guard let cb = queue.makeCommandBuffer() else { throw Failure.resourceCreation }
            func dispatch(_ pso: MTLComputePipelineState, _ setup: (MTLComputeCommandEncoder) -> Void) throws {
                guard let enc = cb.makeComputeCommandEncoder() else { throw Failure.resourceCreation }
                enc.setComputePipelineState(pso)
                setup(enc)
                enc.setBytes(&u, length: MemoryLayout<SmoothUniforms>.stride, index: 0)
                let w = pso.threadExecutionWidth, h = max(1, pso.maxTotalThreadsPerThreadgroup / w)
                enc.dispatchThreadgroups(MTLSize(width: (outSize + w - 1) / w, height: (outSize + h - 1) / h, depth: 1),
                                         threadsPerThreadgroup: MTLSize(width: w, height: h, depth: 1))
                enc.endEncoding()
            }
            // the light's points: its centre, then a ring across it (perpendicular to the direction to the product)
            var points = [lightPosition]
            if p.lightSamples > 1 && p.sampleSpread > 0 {
                let dir = simd_normalize(lightPosition)
                let e1 = abs(dir.z) < 0.999 ? simd_normalize(simd_cross(SIMD3<Float>(0, 0, 1), dir)) : SIMD3<Float>(1, 0, 0)
                let e2 = simd_cross(dir, e1), k = p.lightSamples - 1
                for i in 0..<k {
                    let a = Float(i) / Float(k) * 2 * .pi
                    var q = lightPosition + p.sampleSpread * (cos(a) * e1 + sin(a) * e2 + SIMD3(0, p.sampleBack, p.sampleUp))
                    q.z = max(q.z, 0.25 * simd_length(q))                 // keep every point above the floor
                    points.append(q)
                }
            }
            if points.count > 1 {
                guard let t = device.makeTexture(descriptor: d1) else { throw Failure.resourceCreation }
                ringHard = t
            }
            // each point: hard shadow, its mipmaps, then the soft pass adds its share of the cast shadow to `out`. The
            // contact term is the same for every point: only the centre's hard pass works it out, and the last soft pass
            // applies it to the sum.
            for (k, q) in points.enumerated() {
                let h = k == 0 ? hard : ringHard
                u.lightPos = SIMD4(q, 0)
                u.supersample = UInt32(max(1, k == 0 ? p.supersample : p.sampleSupersample))
                u.steps = UInt32(k == 0 ? p.steps : p.sampleSteps)
                u.contactSteps = k == 0 ? UInt32(p.contactSteps) : 0
                u.accumulate = k == 0 ? 0 : 1
                u.accumWeight = 1 / Float(points.count)
                u.finalPass = k == points.count - 1 ? 1 : 0
                try dispatch(hardPSO) { $0.setTexture(depth, index: 0); $0.setTexture(h, index: 1) }
                guard let blit = cb.makeBlitCommandEncoder() else { throw Failure.resourceCreation }
                blit.generateMipmaps(for: h)
                blit.endEncoding()
                try dispatch(softPSO) { $0.setTexture(h, index: 0); $0.setTexture(out, index: 1); $0.setTexture(hard, index: 2) }
            }
            cb.commit()
            cb.waitUntilCompleted()
            if let e = cb.error { throw Failure.shaderCompilation(String(describing: e)) }
            lastGPUTimeMs = (cb.gpuEndTime - cb.gpuStartTime) * 1000
            return out
        }

        /// Reads a texture from `render` back as floats, row 0 at the top.
        public static func values(of texture: MTLTexture) -> [Float] {
            var v = [Float](repeating: 0, count: texture.width * texture.height)
            v.withUnsafeMutableBytes {
                texture.getBytes($0.baseAddress!, bytesPerRow: texture.width * 4,
                                 from: MTLRegionMake2D(0, 0, texture.width, texture.height), mipmapLevel: 0)
            }
            return v
        }
    }

    nonisolated static let slabShadowMetalSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct Uniforms {
        float4x4 camToWorld;
        float4x4 worldToCam;
        float4 lightPos;
        float4 lightAxisA;
        float4 lightAxisB;
        float tanHalfFov;
        float lightSize;
        float span;
        float thickness;
        uint outSize;
        uint samplesPerSide;
        uint steps;
        uint pad;
    };

    static float hash(uint2 p) {
        uint h = p.x * 1664525u + p.y * 1013904223u;
        h ^= h >> 16; h *= 0x7feb352du; h ^= h >> 15; h *= 0x846ca68bu; h ^= h >> 16;
        return float(h) / 4294967295.0;
    }

    kernel void slabShadow(texture2d<float, access::read> depth [[texture(0)]],
                           texture2d<float, access::write> out [[texture(1)]],
                           constant Uniforms& u [[buffer(0)]],
                           uint2 gid [[thread_position_in_grid]]) {
        if (gid.x >= u.outSize || gid.y >= u.outSize) return;
        float n = float(u.outSize);
        float2 ndc = float2((float(gid.x) + 0.5) / n * 2.0 - 1.0, 1.0 - (float(gid.y) + 0.5) / n * 2.0);
        float3 dirCam = float3(ndc * u.tanHalfFov, -1.0);
        float3 dir = normalize((u.camToWorld * float4(dirCam, 0.0)).xyz);
        float3 origin = u.camToWorld[3].xyz;
        if (dir.z > -1e-4) { out.write(float4(0.0), gid); return; }
        float3 floorPt = origin + dir * (-origin.z / dir.z);
        // pixels the product covers are not floor the camera sees
        uint dw = depth.get_width(), dh = depth.get_height();
        uint2 own = uint2(min(uint((float(gid.x) + 0.5) / n * float(dw)), dw - 1), min(uint((float(gid.y) + 0.5) / n * float(dh)), dh - 1));
        if (depth.read(own).z > 0.5) { out.write(float4(0.0), gid); return; }
        uint k = u.samplesPerSide;
        float jitter = hash(gid);
        uint blocked = 0;
        for (uint sy = 0; sy < k; sy++) {
            for (uint sx = 0; sx < k; sx++) {
                float2 uv = (float2(sx, sy) + fract(float2(jitter, jitter * 7.13) + float2(sx, sy) * 0.618)) / float(k) - 0.5;
                float3 lp = u.lightPos.xyz + (uv.x * u.lightAxisA.xyz + uv.y * u.lightAxisB.xyz) * u.lightSize;
                float3 d = lp - floorPt;
                float dist = length(d);
                d /= dist;
                float tmax = min(dist, u.span);
                bool hit = false;
                for (uint i = 1; i <= u.steps && !hit; i++) {
                    float t = tmax * (float(i) + jitter * 0.5) / float(u.steps + 1);
                    float3 x = floorPt + d * t;
                    float3 p = (u.worldToCam * float4(x, 1.0)).xyz;
                    float z = -p.z;
                    if (z <= 0.0) continue;
                    float2 q = float2(p.x / z / u.tanHalfFov, p.y / z / u.tanHalfFov);
                    float2 px = float2((q.x + 1.0) * 0.5 * float(dw), (1.0 - q.y) * 0.5 * float(dh));
                    if (px.x < 0.0 || px.y < 0.0 || px.x >= float(dw) || px.y >= float(dh)) continue;
                    float4 s = depth.read(uint2(px));
                    if (s.z > 0.5 && z >= s.x - u.thickness && z <= s.y + u.thickness) hit = true;
                }
                if (hit) blocked++;
            }
        }
        out.write(float4(float(blocked) / float(k * k)), gid);
    }


    struct SmoothUniforms {
        float4x4 camToWorld;
        float4x4 worldToCam;
        float4 lightPos;
        float tanHalfFov;
        float lightSize;
        float span;
        float thickness;
        float nearDarkness;
        float farDarkness;
        float fadeDistance;
        float contactRange;
        float contactStrength;
        float searchRadius;
        float maxBlurRadius;
        uint outSize;
        uint steps;
        uint contactSteps;
        float minBlurRadius;
        float penumbraScale;
        float baseBlur;
        uint supersample;
        uint filtered;
        float depthBase;
        uint anisoTaps;
        uint accumulate;
        float accumWeight;
        uint finalPass;
        float contactDirectional;
    };

    // the shape at continuous texel position px: (front, back, 1) inside the product, else (0, 0, 0)
    static float3 slabAt(texture2d<float, access::sample> depth, float2 px, constant SmoothUniforms& u) {
        float4 s;
        if (u.filtered != 0) {
            constexpr sampler bil(filter::linear, address::clamp_to_zero, coord::normalized);
            s = depth.sample(bil, px / float2(depth.get_width(), depth.get_height()));
        } else {
            s = depth.read(uint2(px));
        }
        if (s.z < 0.5) return float3(0.0);
        return float3(s.x / s.z + u.depthBase, s.y / s.z + u.depthBase, 1.0);
    }

    // floor point (z = 0) seen through pixel position p (in output texels); w = 0 when the ray misses the floor
    static float4 floorPoint(float2 p, constant SmoothUniforms& u) {
        float n = float(u.outSize);
        float2 ndc = float2(p.x / n * 2.0 - 1.0, 1.0 - p.y / n * 2.0);
        float3 dir = normalize((u.camToWorld * float4(ndc * u.tanHalfFov, -1.0, 0.0)).xyz);
        float3 o = u.camToWorld[3].xyz;
        if (dir.z > -1e-4) return float4(0.0);
        return float4(o + dir * (-o.z / dir.z), 1.0);
    }

    // distance along `d` from `x0` to the first point inside the slab, or -1 (marching `steps`, denser near the start)
    static float march(texture2d<float, access::sample> depth, float3 x0, float3 d, float tmax, uint steps,
                       constant SmoothUniforms& u) {
        uint dw = depth.get_width(), dh = depth.get_height();
        float zPrev = -(u.worldToCam * float4(x0, 1.0)).z;
        for (uint i = 1; i <= steps; i++) {
            float f = float(i) / float(steps);
            float t = tmax * f * f;
            float3 x = x0 + d * t;
            float3 p = (u.worldToCam * float4(x, 1.0)).xyz;
            float z = -p.z;
            // the segment since the last step spans [zPrev, z] in depth: test that whole window, so a thin part of
            // the product between two steps is never jumped over
            float zLo = min(z, zPrev), zHi = max(z, zPrev);
            zPrev = z;
            if (z <= 0.0) continue;
            float2 q = p.xy / z / u.tanHalfFov;
            float2 px = float2((q.x + 1.0) * 0.5 * float(dw), (1.0 - q.y) * 0.5 * float(dh));
            if (px.x < 0.0 || px.y < 0.0 || px.x >= float(dw) || px.y >= float(dh)) continue;
            float3 s = slabAt(depth, px, u);
            if (s.z > 0.5 && zHi >= s.x - u.thickness && zLo <= s.y + u.thickness) return t;
        }
        return -1.0;
    }

    // pass 1: hard shadow toward the light's centre, distance to the blocker, contact (sky) occlusion
    kernel void slabHard(texture2d<float, access::sample> depth [[texture(0)]],
                         texture2d<half, access::write> hard [[texture(1)]],
                         constant SmoothUniforms& u [[buffer(0)]],
                         uint2 gid [[thread_position_in_grid]]) {
        if (gid.x >= u.outSize || gid.y >= u.outSize) return;
        float4 F = floorPoint(float2(gid) + 0.5, u);
        if (F.w == 0.0) { hard.write(half4(0.0), gid); return; }
        // hard shadow from supersample^2 rays spread over the texel: an anti-aliased edge
        uint ss = u.supersample;
        float hits = 0.0, tsum = 0.0;
        for (uint sy = 0; sy < ss; sy++) {
            for (uint sx = 0; sx < ss; sx++) {
                float4 Fs = floorPoint(float2(gid) + (float2(sx, sy) + 0.5) / float(ss), u);
                if (Fs.w == 0.0) continue;
                float3 toLs = u.lightPos.xyz - Fs.xyz;
                float dLs = length(toLs);
                float ts = march(depth, Fs.xyz, toLs / dLs, min(dLs, u.span), u.steps, u);
                if (ts >= 0.0) { hits += 1.0; tsum += ts; }
            }
        }
        float h = hits / float(ss * ss);
        float tb = hits > 0.0 ? tsum / hits : -1.0;
        // contact: 12 directions over the sky at 35 degrees elevation, closer blockers count more; leaning toward the
        // light's side by contactDirectional
        float ao = 0.0, aw = 0.0;
        float la = atan2(u.lightPos.y - F.y, u.lightPos.x - F.x);
        for (uint k = 0; k < 12; k++) {
            float a = float(k) * 0.5235988;
            float w = u.contactDirectional > 0.0 ? pow(0.5 + 0.5 * cos(a - la), u.contactDirectional) : 1.0;
            aw += w;
            if (w < 1e-3) continue;
            float3 d = float3(cos(a) * 0.8191520, sin(a) * 0.8191520, 0.5735764);
            float t = march(depth, F.xyz, d, u.contactRange, u.contactSteps, u);
            if (t >= 0.0) ao += w * (1.0 - t / u.contactRange);
        }
        ao /= max(aw, 1e-4);
        hard.write(half4(half(h), half(h * max(tb, 0.0)), half(ao), 1.0h), gid);
    }

    // pass 2: percentage-closer soft shadow (blocker search, penumbra from similar triangles, blur that grows with it),
    // darkness fading with the blocker distance, plus the contact shadow
    kernel void slabSoft(texture2d<float, access::sample> hard [[texture(0)]],
                         texture2d<float, access::read_write> out [[texture(1)]],
                         texture2d<float, access::sample> centre [[texture(2)]],
                         constant SmoothUniforms& u [[buffer(0)]],
                         uint2 gid [[thread_position_in_grid]]) {
        if (gid.x >= u.outSize || gid.y >= u.outSize) return;
        constexpr sampler lin(filter::linear, mip_filter::linear, address::clamp_to_edge, coord::normalized);
        float n = float(u.outSize);
        float2 p = float2(gid) + 0.5;
        float4 F = floorPoint(p, u);
        if (F.w == 0.0) { if (u.accumulate == 0) out.write(float4(0.0), gid); return; }
        float2 uv = p / n;
        // blocker distance: the average over shadowed texels around, read from a mip level about the search radius
        // wide (smooth: no taps that jump from one blocker to another)
        // Three widths, the nearer ones weighted far more: where the near search finds nothing the wider ones take over
        // smoothly (wide blurs reach past the search radius), so a blur's tail never ends in a hard line.
        float lodS = log2(max(u.searchRadius, 1.0));
        float4 m = hard.sample(lin, uv, level(lodS)) + 0.05 * hard.sample(lin, uv, level(lodS + 1.5))
                 + 0.0025 * hard.sample(lin, uv, level(lodS + 3.0));
        float4 c1 = centre.sample(lin, uv, level(2.0));   // the contact term, smoothed (the centre point's pass)
        float shadow = 0.0, tb = 0.0;
        if (m.x > 1e-6) {
            tb = m.y / m.x;
            float dL = length(u.lightPos.xyz - F.xyz);
            float w = u.penumbraScale * u.lightSize * tb / max(dL - tb, 0.1) + u.baseBlur;   // blur width on the floor
            float3 Fx = floorPoint(p + float2(1.0, 0.0), u).xyz, Fy = floorPoint(p + float2(0.0, 1.0), u).xyz;
            float sx = max(length(Fx - F.xyz), 1e-5), sy = max(length(Fy - F.xyz), 1e-5);
            float rx = clamp(0.5 * w / sx, u.minBlurRadius, u.maxBlurRadius), ry = clamp(0.5 * w / sy, u.minBlurRadius, u.maxBlurRadius);
            // taps per side along x and y: 3, or more along the long axis so neighbouring taps overlap
            int nx = 3, ny = 3;
            if (u.anisoTaps != 0) {
                if (rx > ry) nx = clamp(int(ceil(3.0 * rx / ry)), 3, 12); else ny = clamp(int(ceil(3.0 * ry / rx)), 3, 12);
            }
            float spacing = max(rx / float(nx), ry / float(ny));
            float lod = max(0.0, log2(max(min(rx, ry) / 2.0, u.anisoTaps != 0 ? spacing * 0.9 : 0.0)));
            float acc = 0.0, wsum = 0.0;
            for (int j = -ny; j <= ny; j++) {
                for (int i = -nx; i <= nx; i++) {
                    float2 o = float2(float(i) / float(nx), float(j) / float(ny));
                    float g = exp(-2.0 * dot(o, o));
                    acc += g * hard.sample(lin, (p + o * float2(rx, ry)) / n, level(lod)).x;
                    wsum += g;
                }
            }
            shadow = acc / wsum;
        }
        float fade = smoothstep(0.0, u.fadeDistance, tb);
        float cast = shadow * mix(u.nearDarkness, u.farDarkness, fade);
        float v = u.accumWeight * cast;
        if (u.accumulate != 0) v += out.read(gid).x;
        if (u.finalPass != 0) v = 1.0 - (1.0 - v) * (1.0 - c1.z * u.contactStrength);
        out.write(float4(v), gid);
    }
    """
}
