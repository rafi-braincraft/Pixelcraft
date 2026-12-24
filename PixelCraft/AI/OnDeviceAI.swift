import CoreImage
import CoreImage.CIFilterBuiltins
import CoreVideo
import Foundation
import FoundationModels
import ImagePlayground
import Metal
#if canImport(MetalFX)
import MetalFX
#endif
import Speech
import Vision

/// Every Vision request goes through `ready`.
nonisolated protocol VisionRequest: VNRequest {}
extension VNRequest: VisionRequest {}
nonisolated extension VisionRequest {
    /// The simulator has no Neural Engine, so there the request has to be moved to the processor. Devices choose for themselves.
    var ready: Self {
        #if targetEnvironment(simulator)
        for (stage, devices) in (try? supportedComputeStageDevices) ?? [:] { setComputeDevice(devices.first { if case .cpu = $0 { true } else { false } }, for: stage) }
        #endif
        return self
    }
}

/// Subject lifting with Vision (the same model as "Lift subject from background"). Keeps the
/// observation so the user can tap individual subjects on and off.
nonisolated final class SubjectSegmentation: @unchecked Sendable {
    let image: CGImage
    private let observation: VNInstanceMaskObservation
    private let handler: VNImageRequestHandler

    init(_ image: CGImage) throws {
        self.image = image
        let request = VNGenerateForegroundInstanceMaskRequest().ready
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        Check.log("finding the subject"); defer { Check.log("subject done") }
        do { try handler.perform([request]) } catch { throw AppError("Cutting out isn't available on this device right now. Close other apps and try again.") }
        guard let obs = request.results?.first, !obs.allInstances.isEmpty else {
            throw AppError("No subject found. Try a photo where the subject stands out from the background.")
        }
        self.observation = obs
        self.handler = handler
    }

    var allInstances: IndexSet { observation.allInstances }

    /// Full-resolution grayscale mask (white = subject) of the chosen instances, its edge laid along the edges in the photo.
    func mask(_ instances: IndexSet) throws -> CGImage {
        let buffer = try observation.generateScaledMaskForImage(forInstances: instances, from: handler)
        let ci = CIImage(cvPixelBuffer: buffer)
        guard let cg = ImageKit.ciContext.createCGImage(ci, from: ci.extent, format: .L8,
                                                        colorSpace: CGColorSpaceCreateDeviceGray()) else {
            throw AppError("Could not read the subject mask.")
        }
        return EdgeFinish.mask(cg, photo: image) ?? cg
    }

    /// Subject over transparency, same size as the photo.
    func cutout(_ instances: IndexSet) throws -> CGImage {
        guard let cg = EdgeFinish.cut(image, try mask(instances)) else { throw AppError("Could not build the cutout.") }
        return cg
    }

    /// Instance under a point given in 0...1 image coordinates (origin top-left); nil = background.
    func instance(at p: CGPoint) -> Int? {
        let buffer = observation.instanceMask
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let x = min(max(Int(p.x * CGFloat(w)), 0), w - 1), y = min(max(Int(p.y * CGFloat(h)), 0), h - 1)
        let row = base.advanced(by: y * CVPixelBufferGetBytesPerRow(buffer)).assumingMemoryBound(to: UInt8.self)
        let label = Int(row[x])
        return label == 0 ? nil : label
    }
}

nonisolated enum OnDeviceAI {
    /// One-shot cutout of every subject. Throws when Vision finds nothing.
    static func removeBackground(_ image: CGImage) throws -> CGImage {
        let seg = try SubjectSegmentation(image)
        return try seg.cutout(seg.allInstances)
    }

    /// How far the picture leans clockwise, in radians, or nil when nothing in it says what is level.
    static func horizonAngle(_ image: CGImage) -> Double? {
        guard let lean = Tilt.measure(image), abs(lean) > 0.1 else { return nil }
        return lean * .pi / 180
    }

    /// Levels the picture and crops away the empty corners.
    static func straighten(_ image: CGImage) -> CGImage? {
        guard let angle = horizonAngle(image) else { return nil }
        return ImageKit.rotated(image, radians: angle, cropToFill: true)
    }

    /// A short human name for what's in the picture ("Sneaker", "Cat"), used to name layers.
    static func label(for image: CGImage) -> String? {
        let request = VNClassifyImageRequest().ready
        try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        guard let best = request.results?.first(where: { $0.confidence > 0.25 }) else { return nil }
        let words = best.identifier.split(separator: "_").filter { $0 != "other" && $0 != "real" }
        guard let first = words.first else { return nil }
        return first.prefix(1).uppercased() + first.dropFirst() + (words.count > 1 ? " " + words.dropFirst().joined(separator: " ") : "")
    }

    // MARK: QR

    static func qrCode(_ text: String, color: CGColor, pixels: Int = 1024) -> CGImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        f.correctionLevel = "M"
        guard var ci = f.outputImage else { return nil }
        let s = CGFloat(pixels) / ci.extent.width
        ci = ci.transformed(by: CGAffineTransform(scaleX: s, y: s))
        let comps = color.converted(to: ImageKit.sRGB, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0, 1]
        let fc = CIFilter.falseColor()
        fc.inputImage = ci
        fc.color0 = CIColor(red: comps[0], green: comps[1], blue: comps[2], alpha: 1)
        fc.color1 = CIColor(red: 1, green: 1, blue: 1, alpha: 0)
        guard let out = fc.outputImage else { return nil }
        return ImageKit.ciContext.createCGImage(out, from: out.extent, format: .RGBA8, colorSpace: ImageKit.sRGB)
    }

    // MARK: Upscale

    /// On-device upscale: MetalFX spatial upscaling for opaque photos, Lanczos + sharpening otherwise.
    static func upscale(_ image: CGImage, factor: Int) -> CGImage? {
        if !ImageKit.hasAlpha(image), let fx = metalFXUpscale(image, factor: factor) { return fx }
        let ci = CIImage(cgImage: image)
        let up = ci.applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: factor, kCIInputAspectRatioKey: 1])
            .applyingFilter("CISharpenLuminance", parameters: [kCIInputSharpnessKey: 0.35, kCIInputRadiusKey: 1.5])
        let rect = CGRect(x: 0, y: 0, width: image.width * factor, height: image.height * factor)
        return ImageKit.ciContext.createCGImage(up, from: rect, format: .RGBA8, colorSpace: ImageKit.sRGB)
    }

    private static func metalFXUpscale(_ image: CGImage, factor: Int) -> CGImage? {
        #if canImport(MetalFX)
        guard let device = MTLCreateSystemDefaultDevice(), MTLFXSpatialScalerDescriptor.supportsDevice(device),
              let queue = device.makeCommandQueue() else { return nil }
        let outW = image.width * factor, outH = image.height * factor
        guard outW <= 16384, outH <= 16384 else { return nil }
        // The system's texture loader mixes up the colour channels of photos from the library, so the pixels go up in a layout of our own.
        guard let c = ImageKit.context(width: image.width, height: image.height) else { return nil }
        c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let desc = MTLFXSpatialScalerDescriptor()
        desc.inputWidth = image.width
        desc.inputHeight = image.height
        desc.outputWidth = outW
        desc.outputHeight = outH
        desc.colorTextureFormat = .rgba8Unorm
        desc.outputTextureFormat = .rgba8Unorm
        desc.colorProcessingMode = .perceptual
        guard let scaler = desc.makeSpatialScaler(device: device) else { return nil }
        let from = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: image.width, height: image.height, mipmapped: false)
        from.usage = scaler.colorTextureUsage
        from.storageMode = .shared
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: outW, height: outH, mipmapped: false)
        td.usage = scaler.outputTextureUsage.union(.shaderRead)
        td.storageMode = .private
        guard let bytes = c.data, let input = device.makeTexture(descriptor: from), let output = device.makeTexture(descriptor: td), let cb = queue.makeCommandBuffer() else { return nil }
        input.replace(region: MTLRegionMake2D(0, 0, image.width, image.height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: c.bytesPerRow)
        scaler.colorTexture = input
        scaler.outputTexture = output
        scaler.inputContentWidth = image.width
        scaler.inputContentHeight = image.height
        scaler.encode(commandBuffer: cb)
        cb.commit()
        cb.waitUntilCompleted()
        guard cb.status == .completed, let ci = CIImage(mtlTexture: output, options: [.colorSpace: ImageKit.sRGB]) else { return nil }
        let flipped = ci.transformed(by: CGAffineTransform(scaleX: 1, y: -1).translatedBy(x: 0, y: -CGFloat(outH)))
        return ImageKit.ciContext.createCGImage(flipped, from: CGRect(x: 0, y: 0, width: outW, height: outH),
                                                format: .RGBA8, colorSpace: ImageKit.sRGB)
        #else
        return nil
        #endif
    }
}

// MARK: - Writing (Apple's on-device language model)

nonisolated enum Writer {
    static var isAvailable: Bool { SystemLanguageModel.default.isAvailable }

    static var unavailableMessage: String {
        switch SystemLanguageModel.default.availability {
        case .available: return ""
        case .unavailable(.deviceNotEligible): return "This device doesn't support Apple Intelligence, which writes text on device."
        case .unavailable(.appleIntelligenceNotEnabled): return "Turn on Apple Intelligence in Settings to write text on device."
        case .unavailable(.modelNotReady): return "Apple Intelligence is still downloading. Try again in a few minutes."
        case .unavailable: return "On-device writing isn't available right now."
        }
    }

    static func write(instructions: String, prompt: String) async throws -> String {
        guard isAvailable else { throw AppError(unavailableMessage) }
        let session = LanguageModelSession(instructions: instructions)
        let response = try await session.respond(to: prompt)
        return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Rewrites a short image prompt into a detailed one; returns the original when the model
    /// isn't available.
    static func enhance(imagePrompt: String) async -> String {
        guard isAvailable, !imagePrompt.isEmpty else { return imagePrompt }
        let out = try? await write(
            instructions: "You expand short image ideas into one vivid, specific image-generation prompt of at most 60 words. Describe subject, setting, lighting, composition and style. Reply with the prompt only, no quotes.",
            prompt: imagePrompt)
        return out?.isEmpty == false ? out! : imagePrompt
    }
}

// MARK: - Speech to text

nonisolated enum Transcriber {
    private final class Once: @unchecked Sendable { var done = false }

    static func transcribe(_ url: URL) async throws -> String {
        let status = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) }
        }
        guard status == .authorized else { throw AppError("Allow speech recognition in Settings to transcribe your recording.") }
        guard let recognizer = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer(), recognizer.isAvailable else {
            throw AppError("Speech recognition isn't available right now.")
        }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = false
        let once = Once()
        return try await withCheckedThrowingContinuation { c in
            recognizer.recognitionTask(with: request) { result, error in
                guard !once.done else { return }
                if let error {
                    once.done = true
                    c.resume(throwing: error)
                } else if let result, result.isFinal {
                    once.done = true
                    c.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }
}

// MARK: - Image Playground (on-device illustrations)

enum PlaygroundImages {
    static func generate(_ prompt: String, style: ImagePlaygroundStyle = .illustration, count: Int = 1) async throws -> [CGImage] {
        let creator = try await ImageCreator()
        let chosen = creator.availableStyles.contains(style) ? style : (creator.availableStyles.first ?? style)
        var out: [CGImage] = []
        for try await image in creator.images(for: [.text(prompt)], style: chosen, limit: count) {
            out.append(image.cgImage)
        }
        guard !out.isEmpty else { throw AppError("Image Playground returned no images.") }
        return out
    }
}
