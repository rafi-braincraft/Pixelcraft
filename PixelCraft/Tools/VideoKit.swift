import AVFoundation
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import VideoToolbox

nonisolated struct VideoInfo: Sendable { var duration = 0.0, size = CGSize(width: 9, height: 16), fps = 30.0, sound = false }

/// Cutting, speed, GIFs and movie writing, all on the device.
nonisolated enum VideoKit {
    static func time(_ s: Double) -> CMTime { CMTime(seconds: s, preferredTimescale: 600) }

    static func info(_ url: URL) async throws -> VideoInfo {
        let a = AVURLAsset(url: url)
        guard let v = try await a.loadTracks(withMediaType: .video).first else { throw AppError("There is no video in this file.") }
        let (size, turn, fps) = try await v.load(.naturalSize, .preferredTransform, .nominalFrameRate), r = CGRect(origin: .zero, size: size).applying(turn)
        return VideoInfo(duration: try await a.load(.duration).seconds, size: CGSize(width: abs(r.width), height: abs(r.height)), fps: fps > 0 ? Double(fps) : 30, sound: try await !a.loadTracks(withMediaType: .audio).isEmpty)
    }

    /// Small pictures spread over the video.
    static func strip(_ url: URL, count: Int, side: Double = 180) async -> [CGImage] {
        let a = AVURLAsset(url: url), g = AVAssetImageGenerator(asset: a)
        g.appliesPreferredTrackTransform = true
        g.maximumSize = CGSize(width: side, height: side)
        guard let d = try? await a.load(.duration).seconds, d > 0 else { return [] }
        var out: [CGImage] = []
        for await r in g.images(for: (0..<count).map { time(d * (Double($0) + 0.5) / Double(count)) }) { if let i = try? r.image { out.append(i) } }
        return out
    }
    static func poster(_ url: URL, side: Double = 600) async -> CGImage? {
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        g.appliesPreferredTrackTransform = true
        g.maximumSize = CGSize(width: side, height: side)
        return try? await g.image(at: .zero).image
    }

    /// Writes one part of a video at a new speed. Frames past 60 a second are dropped, so a fast video stays a normal file.
    static func export(_ url: URL, from: Double, to: Double, speed: Double = 1, sound: Bool = true, preset: String = AVAssetExportPresetHighestQuality, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let a = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true]), c = AVMutableComposition(), r = CMTimeRange(start: time(from), end: time(to))
        guard let v = try await a.loadTracks(withMediaType: .video).first, let t = c.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw AppError("There is no video in this file.") }
        try t.insertTimeRange(r, of: v, at: .zero)
        t.preferredTransform = try await v.load(.preferredTransform)
        let fps = Double(try await v.load(.nominalFrameRate)) * speed
        if sound, let s = try await a.loadTracks(withMediaType: .audio).first {
            // The sound can start later or stop sooner than the picture.
            let have = try await s.load(.timeRange).intersection(r)
            if have.duration > .zero, let t = c.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) { try t.insertTimeRange(have, of: s, at: have.start - r.start) }
        }
        if speed != 1 { c.scaleTimeRange(CMTimeRange(start: .zero, duration: c.duration), toDuration: CMTimeMultiplyByFloat64(c.duration, multiplier: 1 / speed)) }
        // Footage in HEVC, which can have ten bits a colour or be HDR, stays that way.
        let modern = try await v.load(.formatDescriptions).contains { CMFormatDescriptionGetMediaSubType($0) == kCMVideoCodecType_HEVC }
        guard let s = AVAssetExportSession(asset: c, presetName: preset == AVAssetExportPresetHighestQuality && modern && !MovieFormat.everywhere ? AVAssetExportPresetHEVCHighestQuality : preset) else { throw AppError("This video can't be exported.") }
        if fps > 61 {
            var v = try await AVVideoComposition.Configuration(for: c)
            v.frameDuration = CMTime(value: 1, timescale: 30)
            s.videoComposition = AVVideoComposition(configuration: v)
        }
        s.audioTimePitchAlgorithm = .spectral
        s.shouldOptimizeForNetworkUse = true
        let out = TempFiles.newURL("mp4")
        nonisolated(unsafe) let session = s
        let watch = Task { for await state in session.states(updateInterval: 0.2) { if case .exporting(let p) = state { progress(p.fractionCompleted) } } }
        defer { watch.cancel() }
        try await session.export(to: out, as: .mp4)
        return out
    }

    static func gif(_ url: URL, from: Double, to: Double, speed: Double, fps: Double, side: Double, bounce: Bool, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: url)), n = min(max(Int((to - from) / speed * fps), 2), 200), step = (to - from) / Double(n)
        g.appliesPreferredTrackTransform = true
        g.maximumSize = CGSize(width: side, height: side)
        g.requestedTimeToleranceBefore = time(step / 2)
        g.requestedTimeToleranceAfter = time(step / 2)
        var frames: [CGImage] = []
        for await r in g.images(for: (0..<n).map { time(from + step * Double($0)) }) {
            try Task.checkCancellation()
            if let i = try? r.image { frames.append(i) }
            progress(Double(frames.count) / Double(n) * 0.7)
        }
        guard frames.count > 1 else { throw AppError("No pictures could be read from this part of the video.") }
        if bounce { frames += frames.dropFirst().dropLast().reversed() }
        let out = TempFiles.newURL("gif")
        guard let d = CGImageDestinationCreateWithURL(out as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else { throw AppError("The GIF could not be written.") }
        CGImageDestinationSetProperties(d, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        let each = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1 / fps, kCGImagePropertyGIFUnclampedDelayTime: 1 / fps]] as CFDictionary
        for (i, f) in frames.enumerated() { CGImageDestinationAddImage(d, f, each); progress(0.7 + 0.3 * Double(i + 1) / Double(frames.count)) }
        guard CGImageDestinationFinalize(d) else { throw AppError("The GIF could not be written.") }
        return out
    }
}

/// What the video encoder is asked for: the same quality in every picture, so hard scenes get more data and easy ones less.
nonisolated struct MovieFormat {
    let settings: [String: Any]
    /// The pixels the encoder takes.
    let pixels: OSType

    /// H.264 plays everywhere, old devices and shop systems included. HEVC has ten bits a colour, which keeps soft backdrops free of bands.
    static var everywhere: Bool { UserDefaults.standard.string(forKey: "movieFormat") == AppSettings.MovieChoice.h264.rawValue }
    static let color: [String: Any] = [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2]

    init(_ writer: AVAssetWriter, width: Int, height: Int, fps: Double, everywhere: Bool = MovieFormat.everywhere, level: Double = 0.7) {
        func all(_ how: [String: Any]) -> [String: Any] {
            [AVVideoCodecKey: everywhere ? AVVideoCodecType.h264 : .hevc, AVVideoWidthKey: width, AVVideoHeightKey: height, AVVideoColorPropertiesKey: Self.color,
             AVVideoCompressionPropertiesKey: how.merging([AVVideoExpectedSourceFrameRateKey: Int(fps.rounded()), AVVideoMaxKeyFrameIntervalDurationKey: 2]) { $1 }]
        }
        let ten: [String: Any] = everywhere ? [:] : [AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main10_AutoLevel as String], steady = Self.steady.contains(!everywhere)
        // An input made from settings the device doesn't know would stop the app, so the writer is asked first.
        let wish = all(ten.merging(steady ? [kVTCompressionPropertyKey_Quality as String: level + (everywhere ? 0.05 : 0)] : [AVVideoAverageBitRateKey: Self.rate(width, height, fps)]) { $1 })
        let fits = writer.canApply(outputSettings: wish, forMediaType: .video)
        settings = fits ? wish : all([AVVideoAverageBitRateKey: Self.rate(width, height, fps)])
        pixels = fits && !everywhere ? kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange : kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    }
    /// For encoders that only know bit rates.
    private static func rate(_ w: Int, _ h: Int, _ fps: Double) -> Int { Int(20_000_000 * pow(Double(w * h) * fps / (1920 * 1080 * 30), 0.75)) }

    /// Whether the encoders, true for HEVC, can be told a quality.
    private static let steady: Set<Bool> = Set([true, false].filter { hevc in
        var made: VTCompressionSession?, known: CFDictionary?
        VTCompressionSessionCreate(allocator: nil, width: 1280, height: 720, codecType: hevc ? kCMVideoCodecType_HEVC : kCMVideoCodecType_H264, encoderSpecification: nil, imageBufferAttributes: nil, compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &made)
        guard let session = made else { return false }
        defer { VTCompressionSessionInvalidate(session) }
        VTSessionCopySupportedPropertyDictionary(session, supportedPropertyDictionaryOut: &known)
        return (known as? [String: Any])?[kVTCompressionPropertyKey_Quality as String] != nil
    })

    /// Says what the colours of a picture mean, so nobody has to guess.
    static func mark(_ b: CVPixelBuffer) {
        for (k, v) in [(kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2), (kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2), (kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2)] { CVBufferSetAttachment(b, k, v, .shouldPropagate) }
    }
}

/// Writes pictures and a soundtrack to a movie, frame by frame.
nonisolated final class MovieWriter {
    let size: CGSize, fps: Int32
    private let url = TempFiles.newURL("mp4"), writer: AVAssetWriter, pixels: AVAssetWriterInput.PixelBufferReceiver
    /// Runs beside the pictures: the writer holds back whichever of the two gets ahead.
    private let soundtrack: Task<Void, any Error>?
    private var n: Int64 = 0
    private var canvas: CVPixelBuffer?

    init(size: CGSize, fps: Int32 = 30, seconds: Double, sound: URL? = nil) async throws {
        // Encoders want even sides.
        let w = (Int(size.width) / 2) * 2, h = (Int(size.height) / 2) * 2
        self.size = CGSize(width: w, height: h)
        self.fps = fps
        writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let format = MovieFormat(writer, width: w, height: h, fps: Double(fps))
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: format.settings)
        pixels = writer.inputPixelBufferReceiver(for: video, pixelBufferAttributes: CVPixelBufferCreationAttributes(pixelFormatType: CVPixelFormatType(rawValue: format.pixels), size: CVImageSize(width: w, height: h), compatibility: .metalTexture))
        if let sound, let track = try await AVURLAsset(url: sound).loadTracks(withMediaType: .audio).first, let asset = track.asset {
            let r = try AVAssetReader(asset: asset)
            r.timeRange = CMTimeRange(start: .zero, duration: VideoKit.time(seconds))
            let from = r.outputProvider(for: AVAssetReaderTrackOutput(track: track, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false]))
            let to = writer.inputReceiver(for: AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 160_000]))
            try r.start()
            try writer.start()
            writer.startSession(atSourceTime: .zero)
            nonisolated(unsafe) let (reader, pieces, sink) = (r, from, to)
            soundtrack = Task.detached {
                defer { reader.cancelReading() }
                while let s = try await pieces.next() { try await sink.append(s) }
                sink.finish()
            }
        } else {
            soundtrack = nil
            try writer.start()
            writer.startSession(atSourceTime: .zero)
        }
    }

    func add(_ image: CIImage) async throws {
        try Task.checkCancellation()
        guard let b = try pixels.pixelBufferPool?.makeMutablePixelBuffer() else { throw AppError("There isn't enough memory for this video.") }
        b.withUnsafeBuffer { to in MovieFormat.mark(to); autoreleasepool { ImageKit.ciContext.render(image, to: to, bounds: CGRect(origin: .zero, size: size), colorSpace: ImageKit.sRGB) } }
        try await pixels.append(CVReadOnlyPixelBuffer(b), with: CMTime(value: n, timescale: fps))
        n += 1
    }
    /// A picture of any size, made to fill the frame.
    func add(_ image: CGImage) async throws {
        let k = max(size.width / Double(image.width), size.height / Double(image.height))
        try await add(CIImage(cgImage: image).transformed(by: CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: (size.width - Double(image.width) * k) / 2, ty: (size.height - Double(image.height) * k) / 2)))
    }

    /// A frame drawn with Core Graphics, always in the same memory. Making a picture of each frame first would keep all of them until the end.
    func draw(_ work: (CGContext) -> Void) async throws {
        if canvas == nil {
            CVPixelBufferCreate(nil, Int(size.width), Int(size.height), kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:], kCVPixelBufferMetalCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary, &canvas)
        }
        guard let canvas else { throw AppError("There isn't enough memory for this video.") }
        CVPixelBufferLockBaseAddress(canvas, [])
        let ctx = CGContext(data: CVPixelBufferGetBaseAddress(canvas), width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(canvas), space: ImageKit.sRGB,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        if let ctx { ctx.clear(CGRect(origin: .zero, size: size)); autoreleasepool { work(ctx) } }
        CVPixelBufferUnlockBaseAddress(canvas, [])
        guard ctx != nil else { throw AppError("There isn't enough memory for this video.") }
        try await add(CIImage(cvPixelBuffer: canvas, options: [.colorSpace: ImageKit.sRGB]))
    }

    func finish() async throws -> URL {
        pixels.finish()
        try await soundtrack?.value
        writer.endSession(atSourceTime: CMTime(value: n, timescale: fps))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? AppError("The video could not be finished.") }
        return url
    }

    deinit {
        soundtrack?.cancel()
        if writer.status == .writing { writer.cancelWriting() }
    }
}

// MARK: - Music

/// Short backing tracks, worked out note by note, so there is nothing to license.
nonisolated enum BeatMaker {
    enum Kind: String, CaseIterable, Sendable { case bounce = "Bounce", soft = "Soft", drive = "Drive", lofi = "Lo-fi" }

    static func make(_ kind: Kind, bpm: Double, seconds: Double) throws -> URL {
        let rate = 44100.0, n = Int(seconds * rate), beat = 60 / bpm
        var l = [Float](repeating: 0, count: n), r = l, seed: UInt32 = 22222
        func noise() -> Double { seed = seed &* 1664525 &+ 1013904223; return Double(seed) / Double(UInt32.max) * 2 - 1 }
        func add(_ at: Double, _ len: Double, _ gain: Double, _ pan: Double = 0, _ f: (Double) -> Double) {
            let s = Int(at * rate)
            guard s < n, s >= 0 else { return }
            for i in 0..<min(Int(len * rate), n - s) { let v = Float(f(Double(i) / rate) * gain); l[s + i] += v * Float(1 - max(pan, 0)); r[s + i] += v * Float(1 + min(pan, 0)) }
        }
        func hz(_ note: Int) -> Double { 440 * pow(2, Double(note - 69) / 12) }
        let chords: [[Int]] = switch kind { case .bounce: [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]; case .soft: [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]]; case .drive: [[52, 55, 59], [48, 52, 55], [55, 59, 62], [50, 54, 57]]; case .lofi: [[50, 53, 57, 60], [55, 59, 62, 65], [48, 52, 55, 59], [57, 60, 64, 67]] }
        let beats = Int(seconds / beat) + 1, bar = 4
        for b in 0..<beats {
            let t = Double(b) * beat, c = chords[(b / bar) % chords.count]
            // Drums
            if kind != .soft, kind == .drive || b % 2 == 0 || kind == .bounce { var p = 0.0; add(t, 0.28, kind == .lofi ? 0.55 : 0.8) { x in p += 2 * .pi * (45 + 110 * exp(-x * 32)) / rate; return sin(p) * exp(-x * 11) } }
            if b % 2 == 1, kind != .soft { add(t, 0.18, kind == .lofi ? 0.18 : 0.32) { x in noise() * exp(-x * 24) + sin(2 * .pi * 190 * x) * exp(-x * 30) * 0.5 } }
            let hats = kind == .drive ? 4 : 2
            if kind != .soft { for h in 0..<hats { var last = 0.0; add(t + Double(h) * beat / Double(hats) + (kind == .lofi && h % 2 == 1 ? beat * 0.06 : 0), 0.05, h % 2 == 1 ? 0.12 : 0.07, 0.3) { x in let v = noise(), hi = v - last; last = v; return hi * exp(-x * 90) } } }
            // Bass
            let root = c[0] - 24, bass: [Double] = kind == .bounce ? [0, 0.75] : kind == .drive ? [0, 0.5] : [0]
            if kind != .soft || b % bar == 0 { for o in bass { let f = hz(root); add(t + o * beat, kind == .lofi ? beat * 0.9 : beat * 0.45, 0.34) { x in (sin(2 * .pi * f * x) + 0.35 * sin(4 * .pi * f * x)) * min(x * 200, 1) * exp(-x * 3) } } }
            // Chords once a bar, notes over them
            if b % bar == 0 { for (k, note) in c.enumerated() { let f = hz(note), len = beat * Double(bar); add(t, len, kind == .drive ? 0.05 : 0.075, Double(k) * 0.4 - 0.4) { x in (sin(2 * .pi * f * x) + 0.4 * sin(2 * .pi * f * 2.003 * x) + 0.2 * sin(2 * .pi * f * 3 * x)) * min(x * 8, 1) * min((len - x) * 6, 1) } } }
            let steps = kind == .soft || kind == .lofi ? 1 : 2
            for s in 0..<steps { let f = hz(c[(b * steps + s) % c.count] + 12); add(t + Double(s) * beat / Double(steps), 0.5, 0.09, s == 0 ? -0.3 : 0.3) { x in sin(2 * .pi * f * x + 1.6 * sin(2 * .pi * f * 2 * x) * exp(-x * 9)) * exp(-x * 6) * min(x * 400, 1) } }
        }
        // Eased in and out, and kept from clipping.
        let edge = Int(0.7 * rate)
        for i in 0..<n { let k = Float(min(Double(i) / (0.01 * rate), 1) * min(Double(n - i) / Double(edge), 1)); l[i] = tanh(l[i] * 1.1) * 0.8 * k; r[i] = tanh(r[i] * 1.1) * 0.8 * k }
        let url = TempFiles.newURL("caf")
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2), let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n)), let d = buffer.floatChannelData else { throw AppError("The music could not be made.") }
        buffer.frameLength = AVAudioFrameCount(n)
        l.withUnsafeBufferPointer { d[0].update(from: $0.baseAddress!, count: n) }
        r.withUnsafeBufferPointer { d[1].update(from: $0.baseAddress!, count: n) }
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        return url
    }
}

// MARK: - Reels

nonisolated enum ReelClip: Sendable { case photo(CGImage), video(URL, VideoInfo) }

nonisolated struct ReelTemplate: Identifiable, Hashable, Sendable {
    enum Move: Sendable { case push, pull, left, right, up, down, punch, sway }
    enum Cut: Sendable { case none, fade, slide, rise, flash, zoom, whip, spin }
    struct Shot: Hashable, Sendable { var beats: Double, move: Move, cut: Cut; init(_ b: Double, _ m: Move, _ c: Cut) { beats = b; move = m; cut = c } }
    var name: String, bpm: Double, music: BeatMaker.Kind, look: FilterKind, strength: Double, title: String, ending: String, style: Int, shots: [Shot]
    var id: String { name }
    var seconds: Double { length(shots.count) }
    func shot(_ n: Int) -> Shot { shots[n % shots.count] }
    func length(_ n: Int) -> Double { (0..<n).reduce(0) { $0 + shot($1).beats } * 60 / bpm }

    static let all: [ReelTemplate] = [
        ReelTemplate(name: "New in", bpm: 120, music: .bounce, look: .none, strength: 1, title: "NEW IN", ending: "Shop now", style: 0, shots: [Shot(4, .push, .none), Shot(2, .left, .slide), Shot(2, .right, .slide), Shot(4, .pull, .zoom), Shot(4, .push, .flash)]),
        ReelTemplate(name: "Quick cuts", bpm: 128, music: .drive, look: .none, strength: 1, title: "WAIT FOR IT", ending: "", style: 3, shots: [Shot(2, .punch, .none), Shot(1, .punch, .none), Shot(1, .punch, .none), Shot(2, .push, .flash), Shot(1, .punch, .none), Shot(1, .punch, .none), Shot(4, .pull, .whip), Shot(4, .push, .flash)]),
        ReelTemplate(name: "Slow story", bpm: 72, music: .soft, look: .none, strength: 1, title: "A quiet day", ending: "", style: 6, shots: [Shot(4, .push, .none), Shot(4, .left, .fade), Shot(4, .pull, .fade), Shot(4, .right, .fade)]),
        ReelTemplate(name: "Sale", bpm: 126, music: .drive, look: .none, strength: 1, title: "SALE", ending: "Ends Sunday", style: 9, shots: [Shot(2, .punch, .none), Shot(2, .left, .whip), Shot(2, .right, .whip), Shot(2, .punch, .spin), Shot(4, .push, .zoom)]),
        ReelTemplate(name: "Before and after", bpm: 100, music: .bounce, look: .none, strength: 1, title: "BEFORE", ending: "AFTER", style: 1, shots: [Shot(6, .push, .none), Shot(8, .pull, .flash)]),
        ReelTemplate(name: "Travel days", bpm: 110, music: .bounce, look: .none, strength: 1, title: "Somewhere sunny", ending: "", style: 12, shots: [Shot(4, .right, .none), Shot(2, .up, .rise), Shot(2, .left, .slide), Shot(2, .down, .rise), Shot(4, .push, .zoom), Shot(4, .pull, .fade)]),
        ReelTemplate(name: "Behind the scenes", bpm: 84, music: .lofi, look: .none, strength: 1, title: "how it's made", ending: "made by hand", style: 15, shots: [Shot(4, .sway, .none), Shot(2, .push, .none), Shot(2, .left, .none), Shot(4, .sway, .fade), Shot(4, .pull, .fade)]),
        ReelTemplate(name: "Three reasons", bpm: 104, music: .bounce, look: .none, strength: 1, title: "3 REASONS", ending: "Get yours", style: 4, shots: [Shot(4, .push, .none), Shot(4, .push, .slide), Shot(4, .push, .slide), Shot(4, .push, .slide), Shot(4, .pull, .flash)]),
    ]
}

/// Turns photos and clips into a vertical video, in time with its music.
nonisolated struct ReelMaker: Sendable {
    var template: ReelTemplate, clips: [ReelClip], title: String, ending: String
    var size = CGSize(width: 1080, height: 1920)
    /// A sound file to use in place of the template's own music.
    var song: URL?
    var music = true

    /// A clip that gives its picture for any moment, moving only forward.
    private final class Source {
        private let still: CIImage?, reader: AVAssetReader?, frames: AVAssetReaderOutput.Provider<CMReadySampleBuffer<CMSampleBuffer.DynamicContent>>?
        private let turn: CGImagePropertyOrientation, start: Double
        private var now: CIImage?, next: (CIImage, Double)?
        init(_ c: ReelClip, seconds: Double) async throws {
            switch c {
            case .photo(let i): still = CIImage(cgImage: i); reader = nil; frames = nil; turn = .up; start = 0
            case .video(let url, let info):
                still = nil
                let a = AVURLAsset(url: url)
                guard let t = try await a.loadTracks(withMediaType: .video).first else { throw AppError("One of the videos could not be read.") }
                let m = try await t.load(.preferredTransform)
                // Tracks keep their turn for a picture that starts at the top left.
                turn = m.a == 0 && m.b == 1 ? .right : m.a == 0 && m.b == -1 ? .left : m.a == -1 ? .down : .up
                // The middle of a long clip is usually its best part.
                start = max((info.duration - seconds) / 2, 0)
                let r = try AVAssetReader(asset: a)
                r.timeRange = CMTimeRange(start: VideoKit.time(start), duration: VideoKit.time(seconds + 0.5))
                frames = r.outputProvider(for: AVAssetReaderTrackOutput(track: t, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, AVVideoColorPropertiesKey: MovieFormat.color]))
                try r.start()
                reader = r
            }
        }
        func picture(_ t: Double) async throws -> CIImage? {
            if let still { return still }
            while next == nil || next!.1 <= t {
                if let n = next { now = n.0 }
                guard let s = try await frames?.next(), let i = s.withUnsafeSampleBuffer({ CMSampleBufferGetImageBuffer($0).map { CIImage(cvPixelBuffer: $0) } }) else { next = nil; break }
                next = (i.oriented(turn), s.presentationTimeStamp.seconds - start)
            }
            return now ?? next?.0
        }
        deinit { reader?.cancelReading() }
    }

    func render(progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let n = max(clips.count, template.shots.count > clips.count ? template.shots.count : 0), beat = 60 / template.bpm, box = CGRect(origin: .zero, size: size)
        guard !clips.isEmpty else { throw AppError("Choose some clips first.") }
        let total = template.length(n), sound: URL? = !music ? nil : try song ?? BeatMaker.make(template.music, bpm: template.bpm, seconds: total)
        let writer = try await MovieWriter(size: size, seconds: total, sound: sound), frames = Int(total * Double(writer.fps))
        let words = [title, ending].map { t in t.trimmingCharacters(in: .whitespaces).isEmpty ? nil : card(t) }
        var k = 0, from = 0.0, now = try await Source(clips[0], seconds: template.shot(0).beats * beat + 0.5), before: Source?
        for f in 0..<frames {
            let t = Double(f) / Double(writer.fps)
            while k < n - 1, t >= from + template.shot(k).beats * beat - 1e-6 {
                from += template.shot(k).beats * beat
                k += 1
                before = now
                now = try await Source(clips[k % clips.count], seconds: template.shot(k).beats * beat + 0.5)
            }
            let shot = template.shot(k), long = shot.beats * beat, x = t - from, cut = min(0.32, long * 0.4)
            var i = place(try await now.picture(x), shot.move, x / long, box)
            if k > 0, x < cut, shot.cut != .none, let b = before {
                let old = template.shot(k - 1), oldLong = old.beats * beat
                i = Self.join(place(try await b.picture(oldLong + x), old.move, 1 + x / oldLong, box), i, shot.cut, x / cut, box)
            } else if x >= cut { before = nil }
            if let w = words[0], t < max(template.shot(0).beats * beat, 1.6) { i = Self.over(w, i, box, shown: t, left: max(template.shot(0).beats * beat, 1.6) - t) }
            if let w = words[1], t > total - max(template.shot(n - 1).beats * beat, 1.6) { i = Self.over(w, i, box, shown: t - (total - max(template.shot(n - 1).beats * beat, 1.6)), left: 9) }
            try await writer.add(i.cropped(to: box))
            progress(Double(f + 1) / Double(frames))
        }
        return try await writer.finish()
    }

    private func card(_ text: String) -> CIImage? {
        var s = TextStyles.all[template.style % TextStyles.all.count].spec
        s.text = text
        s.fontSize = size.width * 0.13
        var box = ContentDrawing.measure(s)
        // Long lines are made to fit the width.
        if box.width > size.width * 0.86 { s.fontSize *= size.width * 0.86 / box.width; box = ContentDrawing.measure(s) }
        return ContentDrawing.text(s, size: box, scale: 1).map { CIImage(cgImage: $0) }
    }

    private func place(_ image: CIImage?, _ move: ReelTemplate.Move, _ u: Double, _ box: CGRect) -> CIImage {
        guard let image, image.extent.width > 0 else { return CIImage(color: .black).cropped(to: box) }
        let e = image.extent, k = max(box.width / e.width, box.height / e.height)
        var z = 1.0, dx = 0.0, dy = 0.0, turn = 0.0
        switch move {
        case .push: z = 1.02 + 0.10 * u
        case .pull: z = 1.14 - 0.10 * min(u, 1.2)
        case .left: z = 1.14; dx = 0.05 - 0.10 * u
        case .right: z = 1.14; dx = 0.10 * u - 0.05
        case .up: z = 1.14; dy = 0.05 - 0.10 * u
        case .down: z = 1.14; dy = 0.10 * u - 0.05
        case .punch: z = 1.03 + 0.14 * exp(-u * 7)
        case .sway: z = 1.10; turn = sin(u * .pi * 2) * 0.012; dx = sin(u * .pi * 2) * 0.012
        }
        let t = CGAffineTransform(translationX: -e.midX, y: -e.midY).concatenating(CGAffineTransform(scaleX: k * z, y: k * z)).concatenating(CGAffineTransform(rotationAngle: turn)).concatenating(CGAffineTransform(translationX: box.midX + dx * box.width, y: box.midY + dy * box.height))
        let out = image.clampedToExtent().transformed(by: t, highQualityDownsample: k < 0.6).cropped(to: box)
        return template.look == .none ? out : template.look.apply(out, intensity: template.strength).cropped(to: box)
    }

    private static func join(_ a: CIImage, _ b: CIImage, _ cut: ReelTemplate.Cut, _ x: Double, _ box: CGRect) -> CIImage {
        let e = x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
        func fade(_ a: CIImage, _ b: CIImage, _ t: Double) -> CIImage { a.applyingFilter("CIDissolveTransition", parameters: [kCIInputTargetImageKey: b, kCIInputTimeKey: min(max(t, 0), 1)]).cropped(to: box) }
        func about(_ i: CIImage, _ s: Double, _ r: Double = 0) -> CIImage { i.clampedToExtent().transformed(by: CGAffineTransform(translationX: -box.midX, y: -box.midY).concatenating(CGAffineTransform(scaleX: s, y: s)).concatenating(CGAffineTransform(rotationAngle: r)).concatenating(CGAffineTransform(translationX: box.midX, y: box.midY))).cropped(to: box) }
        switch cut {
        case .none: return b
        case .fade: return fade(a, b, x)
        case .slide: return b.transformed(by: CGAffineTransform(translationX: box.width * (1 - e), y: 0)).composited(over: a.transformed(by: CGAffineTransform(translationX: -box.width * e, y: 0)))
        case .rise: return b.transformed(by: CGAffineTransform(translationX: 0, y: -box.height * (1 - e))).composited(over: a.transformed(by: CGAffineTransform(translationX: 0, y: box.height * e)))
        case .flash: return FilterKind.controls(x < 0.35 ? a : b, brightness: (1 - abs(x - 0.35) / 0.65) * 0.85).cropped(to: box)
        case .zoom: return fade(about(a, 1 + e * 0.8), about(b, 1.5 - 0.5 * e), (e - 0.3) / 0.4)
        case .spin: return fade(about(a, 1 + e * 0.6, e * 0.5), about(b, 1.6 - 0.6 * e, (e - 1) * 0.5), (e - 0.3) / 0.4)
        case .whip:
            let moved = b.transformed(by: CGAffineTransform(translationX: box.width * (1 - e), y: 0)).composited(over: a.transformed(by: CGAffineTransform(translationX: -box.width * e, y: 0)))
            return moved.clampedToExtent().applyingFilter("CIMotionBlur", parameters: [kCIInputRadiusKey: sin(x * .pi) * 60, kCIInputAngleKey: 0]).cropped(to: box)
        }
    }

    private static func over(_ word: CIImage, _ i: CIImage, _ box: CGRect, shown: Double, left: Double) -> CIImage {
        let up = min(shown / 0.28, 1), back = 1 + 1.70158 * 1.525, p = up - 1, s = up >= 1 ? 1 : max(1 + (back * p + 1.70158 * 1.525) * p * p, 0.01), a = min(up * 2, 1) * min(max(left / 0.2, 0), 1)
        let e = word.extent, t = CGAffineTransform(translationX: -e.midX, y: -e.midY).concatenating(CGAffineTransform(scaleX: s, y: s)).concatenating(CGAffineTransform(translationX: box.midX, y: box.height * 0.40))
        return word.transformed(by: t).applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: a, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: a, z: 0, w: 0), "inputBVector": CIVector(x: 0, y: 0, z: a, w: 0), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: a)]).composited(over: i)
    }
}

// MARK: - Moving photos

/// A camera move through a still photo. The subject and what is behind it move apart, which gives depth.
nonisolated struct PhotoMotion: Sendable {
    enum Move: String, CaseIterable, Sendable { case push = "Push in", pull = "Pull back", orbit = "Orbit", slide = "Slide", rise = "Rise", hand = "Hand-held" }
    var front: CGImage?
    var back: CGImage

    /// Splits the photo. The hole behind the subject is filled from its surroundings.
    static func split(_ photo: CGImage) throws -> PhotoMotion {
        let i = ImageKit.downscaled(photo, maxSide: 1920)
        guard let seg = try? SubjectSegmentation(i), let cut = try? seg.cutout(seg.allInstances) else { return PhotoMotion(front: nil, back: i) }
        let small = ImageKit.downscaled(i, maxSide: 960)
        guard let mask = ImageKit.alphaMask(of: ImageKit.downscaled(cut, maxSide: 960), dilate: Double(max(small.width, small.height)) * 0.007), let filled = try? Inpaint.fill(small, mask: mask) else { return PhotoMotion(front: nil, back: i) }
        // Only what the subject covered comes from the small filled picture; the rest stays sharp.
        guard let wide = ImageKit.resized(filled, to: ImageKit.size(i)), let hole = ImageKit.resized(mask, to: ImageKit.size(i)), let patch = ImageKit.applyMask(hole, to: wide), let back = ImageKit.composite(patch, over: i) else { return PhotoMotion(front: nil, back: i) }
        return PhotoMotion(front: cut, back: back)
    }

    func frame(_ move: Move, _ u: Double, depth: Double, size: CGSize) -> CIImage {
        let box = CGRect(origin: .zero, size: size), e = u < 0.5 ? 2 * u * u : 1 - pow(-2 * u + 2, 2) / 2
        func at(_ d: Double) -> (z: Double, x: Double, y: Double) {
            // d is how near the plane is: 0 for the background, 1 for the subject.
            let k = 1 + d * depth * 1.4
            switch move {
            case .push: return (1.04 + 0.10 * e * k, 0, 0)
            case .pull: return (1.04 + 0.10 * (1 - e) * k, 0, 0)
            case .orbit: let a = sin(u * 2 * .pi); return (1.10 + 0.02 * d, a * 0.018 * (d > 0 ? k : -0.8), cos(u * 2 * .pi) * 0.004 * k)
            case .slide: return (1.12, (0.03 - 0.06 * e) * (d > 0 ? k : 0.7), 0)
            case .rise: return (1.12, 0, (0.03 - 0.06 * e) * (d > 0 ? k : 0.7))
            case .hand: return (1.08, (sin(u * 9) * 0.6 + sin(u * 23) * 0.25) * 0.008 * k, (cos(u * 11) * 0.6 + sin(u * 19) * 0.25) * 0.008 * k)
            }
        }
        func plane(_ i: CGImage, _ d: Double) -> CIImage {
            let p = at(d), k = max(size.width / Double(i.width), size.height / Double(i.height)) * p.z
            let t = CGAffineTransform(translationX: -Double(i.width) / 2, y: -Double(i.height) / 2).concatenating(CGAffineTransform(scaleX: k, y: k)).concatenating(CGAffineTransform(translationX: box.midX + p.x * size.width, y: box.midY + p.y * size.height))
            return (d == 0 ? CIImage(cgImage: i).clampedToExtent() : CIImage(cgImage: i)).transformed(by: t)
        }
        let b = plane(back, 0).cropped(to: box)
        return front.map { plane($0, 1).composited(over: b).cropped(to: box) } ?? b
    }

    func render(_ move: Move, seconds: Double, depth: Double, size: CGSize, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let w = try await MovieWriter(size: size, seconds: seconds), n = Int(seconds * Double(w.fps))
        for f in 0..<n { try await w.add(frame(move, Double(f) / Double(n), depth: depth, size: w.size)); progress(Double(f + 1) / Double(n)) }
        return try await w.finish()
    }
}
