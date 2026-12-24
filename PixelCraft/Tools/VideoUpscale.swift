import AVFoundation
import CoreImage
import SwiftUI
import VideoToolbox

#if !targetEnvironment(simulator)
/// Apple's video super resolution: it draws detail by looking at the frame before as well. The simulator doesn't have it.
private nonisolated final class Enlarger: @unchecked Sendable {
    /// The largest frames it takes on a phone.
    static func takes(_ w: Int, _ h: Int) -> Bool { VTSuperResolutionScalerConfiguration.isSupported && max(w, h) <= 1440 && min(w, h) <= 1080 }

    private let processor = VTFrameProcessor(), setup: VTSuperResolutionScalerConfiguration, pool: CVPixelBufferPool
    private var last: (source: VTFrameProcessorFrame, output: VTFrameProcessorFrame)?
    var pixelFormat: Any { setup.sourcePixelBufferAttributes[kCVPixelBufferPixelFormatTypeKey as String] ?? kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange }

    init?(width: Int, height: Int) {
        guard Self.takes(width, height), let factor = VTSuperResolutionScalerConfiguration.supportedScaleFactors.filter({ $0 >= 2 }).min(),
              let c = VTSuperResolutionScalerConfiguration(frameWidth: width, frameHeight: height, scaleFactor: factor, inputType: .video, usePrecomputedFlow: false,
                                                           qualityPrioritization: .normal, revision: VTSuperResolutionScalerConfiguration.defaultRevision) else { return nil }
        var made: CVPixelBufferPool?
        CVPixelBufferPoolCreate(nil, nil, c.destinationPixelBufferAttributes as CFDictionary, &made)
        guard let made else { return nil }
        setup = c; pool = made
    }

    /// iOS fetches the model once, the first time any app asks for it.
    func start(_ fetching: @escaping @Sendable (Double) -> Void) async throws {
        if setup.configurationModelStatus != .ready {
            let c = setup, watch = Task { while !Task.isCancelled { fetching(Double(c.configurationModelPercentageAvailable)); try await Task.sleep(for: .milliseconds(400)) } }
            defer { watch.cancel() }
            try await setup.downloadConfigurationModel()
        }
        try processor.startSession(configuration: setup)
    }

    func enlarge(_ picture: CVPixelBuffer, at time: CMTime) async throws -> CVPixelBuffer {
        var made: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
        guard let made, let source = VTFrameProcessorFrame(buffer: picture, presentationTimeStamp: time), let output = VTFrameProcessorFrame(buffer: made, presentationTimeStamp: time),
              let job = VTSuperResolutionScalerParameters(sourceFrame: source, previousFrame: last?.source, previousOutputFrame: last?.output, opticalFlow: nil, submissionMode: .sequential, destinationFrame: output)
        else { throw AppError("There isn't enough memory for this video.") }
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            processor.process(parameters: job) { _, error in if let error { done.resume(throwing: error) } else { done.resume() } }
        }
        last = (source, output)
        return made
    }
    deinit { processor.endSession() }
}
#endif

nonisolated enum VideoUpscale {
    enum Step: Sendable { case fetching(Double), working(Double) }

    /// Whether new detail can be drawn, or the frames can only be resampled.
    static func drawsDetail(_ size: CGSize) -> Bool {
        #if targetEnvironment(simulator)
        false
        #else
        Enlarger.takes(Int(size.width), Int(size.height))
        #endif
    }

    /// Brings a frame to its final size. Without the model it is cleaned first and sharpened afterwards.
    private static func fit(_ picture: CIImage, _ box: CGRect, drawn: Bool) -> CIImage {
        var i = picture
        let down = box.height / i.extent.height, across = box.width / i.extent.width
        if !drawn { i = i.applyingFilter("CINoiseReduction", parameters: ["inputNoiseLevel": 0.01, "inputSharpness": 0.3]).cropped(to: i.extent) }
        i = i.clampedToExtent().applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: down, kCIInputAspectRatioKey: across / down])
        if !drawn { i = i.applyingFilter("CISharpenLuminance", parameters: [kCIInputSharpnessKey: 0.4, kCIInputRadiusKey: 1.6]) }
        return i.cropped(to: box)
    }

    private static func write(_ picture: CVPixelBuffer, _ box: CGRect, drawn: Bool, at: CMTime, to sink: AVAssetWriterInput.PixelBufferReceiver) async throws {
        guard let b = try sink.pixelBufferPool?.makeMutablePixelBuffer() else { throw AppError("There isn't enough memory for this video.") }
        b.withUnsafeBuffer { to in MovieFormat.mark(to); autoreleasepool { ImageKit.ciContext.render(fit(CIImage(cvPixelBuffer: picture), box, drawn: drawn), to: to, bounds: box, colorSpace: ImageKit.sRGB) } }
        try await sink.append(CVReadOnlyPixelBuffer(b), with: at)
    }

    /// The same video with `long` pixels on its longer side. Timing, turn and sound stay as they are.
    @concurrent static func run(_ url: URL, long: Double, tell: @escaping @Sendable (Step) -> Void) async throws -> URL {
        let asset = AVURLAsset(url: url), out = TempFiles.newURL("mp4")
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw AppError("There is no video in this file.") }
        let (natural, turn, rate) = try await track.load(.naturalSize, .preferredTransform, .nominalFrameRate), seconds = try await asset.load(.duration).seconds
        let k = long / max(natural.width, natural.height), w = Int((natural.width * k / 2).rounded()) * 2, h = Int((natural.height * k / 2).rounded()) * 2, box = CGRect(x: 0, y: 0, width: w, height: h)
        guard k > 1.02 else { throw AppError("This video is already that large.") }
        var format: Any = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        #if !targetEnvironment(simulator)
        let enlarger = Enlarger(width: Int(natural.width), height: Int(natural.height))
        if let enlarger { try await enlarger.start { tell(.fetching($0)) }; format = enlarger.pixelFormat }
        #endif

        let reader = try AVAssetReader(asset: asset), frames = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: format, kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](), AVVideoColorPropertiesKey: MovieFormat.color])
        let pictures = reader.outputProvider(for: frames), writer = try AVAssetWriter(outputURL: out, fileType: .mp4)
        let shape = MovieFormat(writer, width: w, height: h, fps: Double(max(rate, 24)), everywhere: false, level: 0.65)
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: shape.settings)
        video.transform = turn
        let sink = writer.inputPixelBufferReceiver(for: video, pixelBufferAttributes: CVPixelBufferCreationAttributes(pixelFormatType: CVPixelFormatType(rawValue: shape.pixels), size: CVImageSize(width: w, height: h)))
        // The sound is copied without being pressed again.
        var sound: Task<Void, any Error>?
        if let s = try await asset.loadTracks(withMediaType: .audio).first, let hint = try await s.load(.formatDescriptions).first {
            let r = try AVAssetReader(asset: asset), from = r.outputProvider(for: AVAssetReaderTrackOutput(track: s, outputSettings: nil)), to = writer.inputReceiver(for: AVAssetWriterInput(mediaType: .audio, outputSettings: nil, sourceFormatHint: hint))
            try r.start(); try reader.start(); try writer.start(); writer.startSession(atSourceTime: .zero)
            nonisolated(unsafe) let (again, pieces, end) = (r, from, to)
            sound = Task.detached {
                defer { again.cancelReading() }
                while let b = try await pieces.next() { try await end.append(b) }
                end.finish()
            }
        } else { try reader.start(); try writer.start(); writer.startSession(atSourceTime: .zero) }
        defer { sound?.cancel(); reader.cancelReading(); if writer.status == .writing { writer.cancelWriting() } }

        while let sample = try await pictures.next() {
            try Task.checkCancellation()
            let at = sample.presentationTimeStamp
            guard case .pixelBuffer(let p) = sample.content else { continue }
            nonisolated(unsafe) var picture: CVPixelBuffer = p.withUnsafeBuffer { $0 }
            #if !targetEnvironment(simulator)
            if let enlarger { picture = try await enlarger.enlarge(picture, at: at) }
            let drawn = enlarger != nil
            #else
            let drawn = false
            #endif
            try await write(picture, box, drawn: drawn, at: at, to: sink)
            tell(.working(at.seconds / max(seconds, 0.1)))
        }
        if let e = reader.error { throw e }
        sink.finish()
        try await sound?.value
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? AppError("The video could not be finished.") }
        return out
    }
}

/// Small and old videos at a size that suits today's screens.
struct UpscaleVideoScreen: View {
    @State private var url: URL?
    @State private var info = VideoInfo()
    @State private var long = 1920.0
    @State private var player = LoopPlayer()
    @State private var made: URL?
    @State private var busy: String?
    @State private var error: String?
    @State private var work: Task<Void, Never>?
    private var side: Double { max(info.size.width, info.size.height) }
    private var sizes: [(String, Double)] { [("Full HD", 1920.0), ("2K", 2560), ("4K", 3840)].filter { $0.1 > side * 1.1 && $0.1 <= side * 4 } }

    var body: some View {
        ToolScreen(tool: .upscaleVideo, busy: busy, error: $error) {
            if url != nil {
                VStack(spacing: 14) {
                    LoopView(player: player).aspectRatio(info.size, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).frame(maxWidth: .infinity, maxHeight: .infinity)
                    if sizes.isEmpty { Text("This video is already 4K, so there is nothing to gain.").font(.subheadline).foregroundStyle(.secondary) } else {
                        Picker("Size", selection: $long) { ForEach(sizes, id: \.1) { Text($0.0).tag($0.1) } }.pickerStyle(.segmented)
                        Text("\(Int(info.size.width)) × \(Int(info.size.height)) becomes \(Int(info.size.width * long / max(side, 1))) × \(Int(info.size.height * long / max(side, 1)))").font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                        Text(VideoUpscale.drawsDetail(info.size) ? "New detail is drawn on this device. A minute of video takes a few minutes." : "Enlarged and sharpened on this device. This size is too large for drawing new detail.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        if let made { MovieActions(url: made, tool: .upscaleVideo) } else {
                            Button { run() } label: { Label("Enlarge", systemImage: "arrow.up.right.video").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).controlSize(.large)
                        }
                    }
                }.padding(.horizontal).padding(.bottom, 10)
            } else { VStack { VideoDropZone(subtitle: "Old phones, chat apps, small downloads") { load($0) }; Spacer() }.padding() }
        } trailing: { if url != nil { if busy != nil { Button("Cancel") { work?.cancel() } } else { Button("New video") { player.stop(); url = nil; made = nil } } } }
        .onChange(of: long) { made = nil }
        .onDisappear { player.stop(); work?.cancel() }
    }

    private func load(_ u: URL) {
        Task {
            do {
                info = try await VideoKit.info(u)
                url = u; made = nil
                long = sizes.first?.1 ?? 1920
                player.load(u, from: 0, to: info.duration)
                player.play()
            } catch { self.error = error.localizedDescription }
        }
    }
    private func run() {
        guard let url else { return }
        busy = "Starting"
        player.pause()
        let l = long
        work = Task {
            defer { busy = nil }
            do {
                let done = try await VideoUpscale.run(url, long: l) { s in
                    Task { @MainActor in
                        guard busy != nil else { return }
                        busy = switch s { case .fetching(let p): "Fetching Apple's enlarging model \(Int(p * 100)) %"; case .working(let p): "Enlarging \(Int(p * 100)) %" }
                    }
                }
                made = done
                player.load(done, from: 0, to: info.duration)
                player.play()
                Haptics.success()
            } catch is CancellationError {} catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
}
