import SwiftUI

/// Finds what a finger drew around.
nonisolated enum Lasso {
    /// What stands out inside the ring, white on black and as large as the picture. When nothing does, the inside of the ring itself.
    static func mask(_ ring: [CGPoint], in image: CGImage) throws -> CGImage {
        let W = Double(image.width), H = Double(image.height), whole = CGRect(x: 0, y: 0, width: W, height: H)
        let path = CGMutablePath()
        path.addLines(between: ring.map { CGPoint(x: min(max($0.x, 0), 1) * W, y: min(max($0.y, 0), 1) * H) })
        path.closeSubpath()
        let b = path.boundingBox
        guard min(b.width, b.height) > min(W, H) * 0.02 else { throw AppError("Draw a ring around something to choose it.") }
        let room = b.insetBy(dx: -b.width * 0.15, dy: -b.height * 0.15).intersection(whole).integral
        let found = image.cropping(to: room).flatMap { try? SubjectSegmentation($0) }.flatMap { try? $0.mask($0.allInstances) }
        guard let c = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { throw AppError("There isn't enough memory for this picture.") }
        c.setFillColor(gray: 0, alpha: 1); c.fill(whole)
        c.translateBy(x: 0, y: H); c.scaleBy(x: 1, y: -1)
        // Rings are drawn quickly and cut corners, so the subject may stick out a little.
        c.addPath(path.union(path.copy(strokingWithWidth: min(b.width, b.height) * 0.1, lineCap: .round, lineJoin: .round, miterLimit: 1)))
        c.clip()
        if let found { CanvasRenderer.draw(found, in: room, c) } else {
            c.resetClip(); c.addPath(path); c.setFillColor(gray: 1, alpha: 1); c.fillPath()
        }
        guard let made = c.makeImage(), light(made) > 0.0002 else { throw AppError("Nothing in the ring stands out. Try a wider ring, or use the brush.") }
        return made
    }

    /// Adds what was circled, or takes it out when it was already in.
    static func toggle(_ part: CGImage, in base: CGImage?, size: CGSize) -> CGImage? {
        guard let base else { return part }
        let p = CIImage(cgImage: part), b = CIImage(cgImage: base), box = CGRect(origin: .zero, size: size)
        let both = p.applyingFilter("CIMultiplyBlendMode", parameters: [kCIInputBackgroundImageKey: b])
        let shared = ImageKit.ciContext.createCGImage(both, from: box, format: .L8, colorSpace: CGColorSpaceCreateDeviceGray()).map(light) ?? 0
        let out = shared > light(part) * 0.6
            ? p.applyingFilter("CIColorInvert").applyingFilter("CIMultiplyBlendMode", parameters: [kCIInputBackgroundImageKey: b])
            : p.applyingFilter("CILightenBlendMode", parameters: [kCIInputBackgroundImageKey: b])
        return ImageKit.ciContext.createCGImage(out, from: box, format: .L8, colorSpace: CGColorSpaceCreateDeviceGray())
    }

    /// Part of a mask that is white.
    private static func light(_ mask: CGImage) -> Double {
        let n = 96
        var px = [UInt8](repeating: 0, count: n * n)
        px.withUnsafeMutableBytes { CGContext(data: $0.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)?.draw(mask, in: CGRect(x: 0, y: 0, width: n, height: n)) }
        return Double(px.reduce(0) { $0 + Int($1) }) / Double(255 * n * n)
    }
}

/// How the parts of a picture that aren't chosen are drawn.
nonisolated enum SplashStyle: String, CaseIterable, Sendable {
    case mono = "Black and white", faded = "Faded", dark = "Dark", tint = "One colour", soft = "Blurred"

    func draw(_ i: CIImage, strength k: Double, color: RGBA) -> CIImage {
        let grey = i.applyingFilter("CIPhotoEffectNoir").applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 0.95, kCIInputBrightnessKey: 0.03])
        let full: CIImage = switch self {
        case .mono: grey
        case .faded: i.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.25, kCIInputContrastKey: 0.8, kCIInputBrightnessKey: 0.14])
        case .dark: i.applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: -2.2]).applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.6])
        case .tint: CIImage(color: CIColor(red: color.r, green: color.g, blue: color.b)).cropped(to: i.extent).applyingFilter("CIMultiplyBlendMode", parameters: [kCIInputBackgroundImageKey: grey.applyingFilter("CIColorControls", parameters: [kCIInputBrightnessKey: 0.22])])
        case .soft: i.clampedToExtent().applyingGaussianBlur(sigma: min(i.extent.width, i.extent.height) * 0.025).cropped(to: i.extent)
        }
        return i.applyingFilter("CIDissolveTransition", parameters: [kCIInputTargetImageKey: full, kCIInputTimeKey: k]).cropped(to: i.extent)
    }
}

/// Keeps one thing in colour and quietens the rest.
struct SplashScreen: View {
    @State private var image: CGImage?
    @State private var found: SubjectSegmentation?
    @State private var chosen = IndexSet()
    @State private var base: CGImage?
    @State private var strokes: [Stroke2D] = []
    @State private var mode = 0
    @State private var brush = 0.08
    @State private var style: SplashStyle? = .mono
    @State private var strength = 1.0
    @State private var color = RGBA.palette[9]
    @State private var swapped = false
    @State private var result: CGImage?
    @State private var busy: String?
    @State private var error: String?
    @State private var drawing: Task<Void, Never>?

    var body: some View {
        PhotoTool(tool: .splash, busy: busy, error: $error, image: $image, hint: "One thing in colour, the rest in black and white", changed: { load($0) }) {
            if let image {
                PaintView(size: ImageKit.size(image), strokes: $strokes, brush: mode == 3 ? 0.012 : brush, erase: mode == 2, color: mode == 3 ? .accentColor : .clear, tapped: mode == 0 ? { tap($0) } : nil, finished: { if mode == 3 { circle() } else { draw() } }) {
                    Image(decorative: result ?? image, scale: 1).resizable()
                }
            }
        } controls: {
            Picker("Area", selection: $mode) { Text("Tap").tag(0); Text("Circle").tag(3); Text("Paint").tag(1); Text("Unpaint").tag(2) }.pickerStyle(.segmented)
            if mode == 1 || mode == 2 { BrushRow(size: $brush) } else {
                Text(mode == 3 ? "Draw around something to add it, or to drop it again." : "Tap a subject to keep it in colour, or to let it go.").font(.footnote).foregroundStyle(.secondary)
            }
            ChipRow(items: SplashStyle.allCases, title: { $0.rawValue }, selection: Binding(get: { style }, set: { style = $0 ?? style })).padding(.horizontal, -16)
            if style == .tint { SwatchRow(title: "Colour", selected: color) { color = $0 } }
            LabeledSlider(title: "Strength", value: $strength, range: 0.1...1)
            Toggle("Change the subject instead", isOn: $swapped).font(.subheadline)
            if let result { ResultActions(image: result, tool: .splash) }
        }
        .onChange(of: [AnyHashable(style), AnyHashable(strength), AnyHashable(color), AnyHashable(swapped)]) { draw() }
    }

    private func load(_ i: CGImage) {
        strokes = []; result = nil; found = nil; base = nil; chosen = []
        busy = "Finding the subject"
        Task {
            defer { busy = nil }
            if ImageKit.isCutout(i) { base = await backgroundValue { ImageKit.alphaMask(of: i) }; draw(); return }
            if let s = try? await inBackground({ try SubjectSegmentation(i) }) { found = s; chosen = s.allInstances; await choose() } else {
                mode = 1
                error = "Nothing stood out by itself. Paint over what should stay in colour."
            }
        }
    }
    private func choose() async {
        guard let found else { return }
        let c = chosen
        base = c.isEmpty ? nil : try? await inBackground { try found.mask(c) }
        draw()
    }
    private func tap(_ p: CGPoint) {
        guard let found, let n = found.instance(at: p) else { return }
        if chosen.contains(n) { chosen.remove(n) } else { chosen.insert(n) }
        Haptics.tap()
        Task { await choose() }
    }
    private func circle() {
        guard let image, let ring = strokes.popLast() else { return }
        busy = "Finding what you circled"
        Task {
            defer { busy = nil }
            do {
                let old = base
                base = try await inBackground { Lasso.toggle(try Lasso.mask(ring.points, in: image), in: old, size: ImageKit.size(image)) }
                Haptics.tap(); draw()
            } catch { self.error = error.localizedDescription }
        }
    }
    private func draw() {
        guard let image, let style, base != nil || !strokes.isEmpty else { result = nil; return }
        drawing?.cancel()
        let b = base, s = strokes, k = strength, c = color, flip = swapped
        drawing = Task {
            try? await Task.sleep(for: .milliseconds(30))
            guard !Task.isCancelled else { return }
            let made = await backgroundValue { () -> CGImage? in
                guard let area = Painting.mask(s, width: image.width, height: image.height, over: b, soft: 1.5) else { return nil }
                let i = CIImage(cgImage: image), quiet = style.draw(i, strength: k, color: c)
                let out = (flip ? quiet : i).applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: flip ? i : quiet, kCIInputMaskImageKey: CIImage(cgImage: area)])
                return ImageKit.ciContext.createCGImage(out, from: i.extent, format: .RGBA8, colorSpace: ImageKit.sRGB)
            }
            if !Task.isCancelled { result = made }
        }
    }
}
