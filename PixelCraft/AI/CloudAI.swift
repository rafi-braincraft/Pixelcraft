import CoreGraphics
import Foundation

/// The hosted models PixelCraft uses on fal.ai. Each can be overridden in Settings ▸ AI ▸ Models,
/// but the replacement must accept the same inputs.
nonisolated enum AIModel: String, CaseIterable, Identifiable, Sendable {
    case edit, editAlt, textToImage, textToImageFast, vectorImage, fill, erase, upscaleFast, upscaleMax,
         video, videoEdit, speech, talkingVideo, cutoutHD

    var id: Self { self }

    var defaultID: String {
        switch self {
        case .edit: "fal-ai/nano-banana/edit"
        case .editAlt: "fal-ai/bytedance/seedream/v4/edit"
        case .textToImage: "fal-ai/nano-banana"
        case .textToImageFast: "fal-ai/flux/schnell"
        case .vectorImage: "fal-ai/recraft/v3/text-to-image"
        case .fill: "fal-ai/flux-pro/v1/fill"
        case .erase: "fal-ai/bria/eraser"
        case .upscaleFast: "fal-ai/esrgan"
        case .upscaleMax: "fal-ai/clarity-upscaler"
        case .video: "fal-ai/minimax/hailuo-02/standard/image-to-video"
        case .videoEdit: "fal-ai/kling-video/o3/standard/video-to-video/edit"
        case .speech: "fal-ai/minimax/speech-02-hd"
        case .talkingVideo: "fal-ai/bytedance/omnihuman"
        case .cutoutHD: "fal-ai/birefnet/v2"
        }
    }

    var title: String {
        switch self {
        case .edit: "Image editing (Gemini / Nano Banana)"
        case .editAlt: "Image editing (Seedream)"
        case .textToImage: "Text to image (quality)"
        case .textToImageFast: "Text to image (fast)"
        case .vectorImage: "Logos & illustrations"
        case .fill: "Generative fill / expand / AI backgrounds"
        case .erase: "Object eraser"
        case .upscaleFast: "Upscale (fast)"
        case .upscaleMax: "Upscale (max) / enhance details"
        case .video: "Image to video"
        case .videoEdit: "Video editing with words"
        case .speech: "Text to speech"
        case .talkingVideo: "Talking actor video"
        case .cutoutHD: "HD background removal"
        }
    }
}

/// Which hosted editor to use for prompt edits.
nonisolated enum EditEngine: String, CaseIterable, Identifiable, Sendable {
    case gemini = "Gemini", seedream = "Seedream"
    var id: Self { self }
}

nonisolated enum ImageStyle: String, CaseIterable, Identifiable, Sendable {
    case photo = "Photos", logo = "Logos", emoji = "Emojis", mockup = "Mockups", poster = "Posters"
    var id: Self { self }
}

/// High-level cloud operations. Every call uploads its inputs as data URIs, runs one fal.ai
/// model through the queue and downloads the outputs.
nonisolated struct CloudAI: Sendable {
    let client: FalClient
    let models: [AIModel: String]

    @MainActor static func current() throws -> CloudAI {
        let s = AppSettings.shared
        guard s.hasCloudKey else { throw FalError.noKey }
        var map: [AIModel: String] = [:]
        for m in AIModel.allCases { map[m] = s.model(m) }
        return CloudAI(client: FalClient(key: s.falKey), models: map)
    }

    private func id(_ m: AIModel) -> String { models[m] ?? m.defaultID }

    private func uri(_ image: CGImage, png: Bool = false, maxSide: Int = 2048) throws -> JSON {
        guard let s = ImageKit.dataURI(image, maxSide: maxSide, forcePNG: png) else { throw AppError("Could not encode the image.") }
        return .string(s)
    }

    private func images(from output: JSON) async throws -> [CGImage] {
        let urls = output.imageURLs
        guard !urls.isEmpty else { throw FalError.noOutput }
        var out: [CGImage] = []
        for u in urls {
            let data = try await client.download(u)
            if let img = ImageKit.load(data, maxPixelSize: 8192) { out.append(img) }
        }
        guard !out.isEmpty else { throw FalError.noOutput }
        return out
    }

    // MARK: Images

    /// Prompt edit with one or more reference images (the first is the one being edited).
    func edit(_ inputs: [CGImage], prompt: String, engine: EditEngine = .gemini, count: Int = 1,
              aspect: String? = nil) async throws -> [CGImage]
    {
        let urls = try inputs.map { try uri($0) }
        var input: [String: JSON] = ["prompt": .string(prompt), "image_urls": .array(urls),
                                     "num_images": .number(Double(count))]
        let model: String
        switch engine {
        case .gemini:
            model = id(.edit)
            input["output_format"] = "png"
            if let aspect { input["aspect_ratio"] = .string(aspect) }
        case .seedream:
            model = id(.editAlt)
            input["image_size"] = "auto_2K"
        }
        return try await images(from: client.run(model, input: .object(input), timeout: 240))
    }

    /// Text to image. `aspect` is like "1:1", "4:5", "16:9".
    func generate(_ prompt: String, style: ImageStyle, aspect: String = "1:1", count: Int = 1, fast: Bool = false) async throws -> [CGImage] {
        switch style {
        case .logo, .emoji:
            let recraftStyle = style == .logo ? "vector_illustration" : "digital_illustration"
            var out: [CGImage] = []
            for _ in 0..<max(count, 1) {
                let r = try await client.run(id(.vectorImage), input: ["prompt": .string(prompt), "style": .string(recraftStyle),
                                                                       "image_size": .string(Self.sizeEnum(aspect))], timeout: 180)
                out += try await images(from: r)
            }
            return out
        default:
            if fast {
                let r = try await client.run(id(.textToImageFast), input: [
                    "prompt": .string(prompt), "image_size": .string(Self.sizeEnum(aspect)),
                    "num_images": .number(Double(count)), "output_format": "png",
                ], timeout: 120)
                return try await images(from: r)
            }
            let r = try await client.run(id(.textToImage), input: [
                "prompt": .string(prompt), "aspect_ratio": .string(aspect), "num_images": .number(Double(count)),
                "output_format": "png",
            ], timeout: 240)
            return try await images(from: r)
        }
    }

    /// Repaints the white area of `mask` from `prompt`. Image and mask must be the same size.
    func fill(_ image: CGImage, mask: CGImage, prompt: String) async throws -> CGImage {
        let r = try await client.run(id(.fill), input: [
            "prompt": .string(prompt.isEmpty ? "seamless natural continuation of the image" : prompt),
            "image_url": try uri(image, png: true), "mask_url": try uri(mask, png: true),
            "output_format": "png", "safety_tolerance": "2",
        ], timeout: 240)
        return try await images(from: r)[0]
    }

    /// Removes what the white area of `mask` covers.
    func erase(_ image: CGImage, mask: CGImage) async throws -> CGImage {
        let r = try await client.run(id(.erase), input: [
            "image_url": try uri(image, png: true), "mask_url": try uri(mask, png: true), "mask_type": "manual",
        ], timeout: 180)
        return try await images(from: r)[0]
    }

    /// Fast: Real-ESRGAN. Max: Clarity (adds detail; `creativity` 0...1, `resemblance` 0...1).
    func upscale(_ image: CGImage, factor: Double, max: Bool, creativity: Double = 0.35,
                 resemblance: Double = 0.6, prompt: String? = nil) async throws -> CGImage
    {
        if max {
            var input: [String: JSON] = ["image_url": try uri(image), "upscale_factor": .number(factor),
                                         "creativity": .number(creativity), "resemblance": .number(resemblance)]
            if let prompt, !prompt.isEmpty { input["prompt"] = .string(prompt) }
            return try await images(from: client.run(id(.upscaleMax), input: .object(input), timeout: 300))[0]
        }
        let r = try await client.run(id(.upscaleFast), input: [
            "image_url": try uri(image, png: ImageKit.hasAlpha(image)), "scale": .number(factor),
            "model": "RealESRGAN_x4plus", "output_format": "png",
        ], timeout: 240)
        return try await images(from: r)[0]
    }

    /// Server-side background removal (BiRefNet) at 2K, for when on-device lifting isn't enough.
    func removeBackgroundHD(_ image: CGImage) async throws -> CGImage {
        let r = try await client.run(id(.cutoutHD), input: [
            "image_url": try uri(image), "model": "General Use (Heavy)", "operating_resolution": "2048x2048",
            "output_format": "png", "refine_foreground": true,
        ], timeout: 180)
        return try await images(from: r)[0]
    }

    // MARK: Video & audio

    /// Image-to-video. `duration` "6" or "10"; `resolution` "512P" or "768P".
    func video(start: CGImage, end: CGImage?, prompt: String, duration: String, resolution: String) async throws -> URL {
        var input: [String: JSON] = ["prompt": .string(prompt), "image_url": try uri(start),
                                     "duration": .string(duration), "resolution": .string(resolution),
                                     "prompt_optimizer": true]
        if let end { input["end_image_url"] = try uri(end) }
        let r = try await client.run(id(.video), input: .object(input), timeout: 900)
        guard let url = r.videoURL else { throw FalError.noOutput }
        return try await saveDownload(url, ext: "mp4")
    }

    /// Changes a clip the way `prompt` says. The model takes MP4 files of 3 to 15 seconds with sides from 720 to 3840 pixels.
    func editVideo(_ file: URL, prompt: String, keepSound: Bool) async throws -> URL {
        let clip = try Data(contentsOf: file).base64EncodedString()
        let r = try await client.run(id(.videoEdit), input: ["prompt": .string("Edit @Video1: \(prompt)"), "video_url": .string("data:video/mp4;base64," + clip), "keep_audio": .bool(keepSound)], timeout: 900)
        guard let url = r.videoURL else { throw FalError.noOutput }
        return try await saveDownload(url, ext: "mp4")
    }

    /// Text to speech; returns the hosted audio URL (fal keeps it long enough to feed the next model).
    func speech(_ text: String, voice: String, speed: Double = 1) async throws -> URL {
        let r = try await client.run(id(.speech), input: [
            "text": .string(text), "voice_setting": ["voice_id": .string(voice), "speed": .number(speed)],
            "output_format": "url",
        ], timeout: 180)
        guard let url = r.audioURL else { throw FalError.noOutput }
        return url
    }

    /// Talking video from a portrait and an audio file (URL or data URI, under 30 s).
    func talkingVideo(portrait: CGImage, audio: String) async throws -> URL {
        let r = try await client.run(id(.talkingVideo), input: ["image_url": try uri(portrait), "audio_url": .string(audio)],
                                     timeout: 900)
        guard let url = r.videoURL else { throw FalError.noOutput }
        return try await saveDownload(url, ext: "mp4")
    }

    func saveDownload(_ url: URL, ext: String) async throws -> URL {
        let data = try await client.download(url)
        let dst = TempFiles.newURL(ext)
        try data.write(to: dst)
        return dst
    }

    static func sizeEnum(_ aspect: String) -> String {
        switch aspect {
        case "1:1": "square_hd"
        case "4:5", "3:4", "2:3": "portrait_4_3"
        case "9:16": "portrait_16_9"
        case "16:9", "21:9": "landscape_16_9"
        default: "landscape_4_3"
        }
    }
}
