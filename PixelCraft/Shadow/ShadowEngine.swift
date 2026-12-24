import CoreGraphics
import Foundation
import simd

/// 3D product shadows for layers, made on the device by ShadowKit. The product's shape is read once per picture;
/// after that every light only takes a moment.
actor ShadowEngine {
    static let shared = ShadowEngine()

    /// Room around the picture for the shadow to fall into, as fractions of its size. A shadow gets as long as its product is tall,
    /// however narrow that is, and ShadowKit follows it for 1.4 times the longer side from the middle.
    private struct Room {
        let side: Double, top = 0.15, bottom: Double
        init(_ p: CGImage) {
            let w = Double(p.width), h = Double(p.height), long = max(w, h)
            side = (1.4 * long - w / 2) / w
            bottom = max(0.4, 0.5 * long / h)
        }
        var rect: CGRect { CGRect(x: -side, y: -top, width: 1 + 2 * side, height: 1 + top + bottom) }
    }
    /// Shadows are soft, so this many pixels are plenty even for a 4K export.
    private static let longSide = 1200.0

    private var loading: Task<Shadow3D.Engine, Error>?
    /// The newest last. A picture whose shape is still being read is in here too, so asking again waits for the same answer.
    private var subjects: [(key: String, reading: Task<Shadow3D.Subject, Error>)] = []

    struct Result: Sendable {
        var image: CGImage
        /// Where the shadow sits, in units of the picture's size from its top left corner.
        var unitRect: CGRect
    }

    private func engine() async throws -> Shadow3D.Engine {
        if loading == nil { loading = Task { Check.log("shadow model begins"); defer { Check.log("shadow model done") }; return try await Shadow3D.Engine.load(computeUnits: Check.units) } }
        do { return try await loading!.value } catch { loading = nil; throw error }
    }

    /// Loads the model early, so the first shadow comes quicker.
    func warmUp() async { _ = try? await engine() }

    private func subject(_ picture: CGImage, _ key: String) async throws -> Shadow3D.Subject {
        if let n = subjects.firstIndex(where: { $0.key == key }) {
            let hit = subjects.remove(at: n)
            subjects.append(hit)
            return try await hit.reading.value
        }
        let reading = Task { try await read(picture) }
        subjects.append((key, reading))
        if subjects.count > 6 { subjects.removeFirst() }
        do { return try await reading.value } catch { subjects.removeAll { $0.key == key }; throw error }
    }

    private func read(_ picture: CGImage) async throws -> Shadow3D.Subject {
        let e = try await engine(), w = Double(picture.width), h = Double(picture.height), room = Room(picture)
        let full = CGSize(width: w * room.rect.width, height: h * room.rect.height), k = min(1, Self.longSide / max(full.width, full.height))
        guard let ctx = ImageKit.context(width: Int(full.width * k), height: Int(full.height * k)) else { throw AppError("Could not make room for the shadow.") }
        ctx.interpolationQuality = .high
        ctx.draw(picture, in: CGRect(x: w * room.side * k, y: h * room.bottom * k, width: w * k, height: h * k))
        guard let padded = ctx.makeImage() else { throw AppError("Could not make room for the shadow.") }
        Check.log("reading the shape")
        let made = try await e.prepare(padded)
        let how = await e.diagnostics
        Check.log("shape read: \(how)")
        return made
    }

    func shadow(_ picture: CGImage, key: String, style s: ShadowStyle, preview: Bool = false) async throws -> Result {
        let subject = try await subject(picture, key), e = try await engine()
        let pad = s.preset.flatMap(Shadow3D.Light.Preset.init)?.pad(estimate: subject.lightEstimate) ?? SIMD2(Float(s.padX), Float(s.padY))
        let made = try await e.shadow(for: subject, light: .init(pad: pad, height: Float(s.height), size: Float(s.lightSize)),
                                      lift: Float(s.lift), darkness: Float(s.darkness), quality: preview ? .preview : .full)
        guard let image = made.layer(color: SIMD3(Float(s.color.r), Float(s.color.g), Float(s.color.b)), opacity: Float(s.strength)) else { throw AppError("Could not draw the shadow.") }
        return Result(image: Self.faded(image), unitRect: Room(picture).rect)
    }

    /// A low light throws shadows longer than any room. They end softly instead of at a line.
    private static func faded(_ i: CGImage) -> CGImage {
        let w = Double(i.width), h = Double(i.height), grey = CGColorSpaceCreateDeviceGray(), edge = min(w, h) * 0.12
        guard let m = CGContext(data: nil, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: 0, space: grey, bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let ramp = CGGradient(colorsSpace: grey, colors: [CGColor(gray: 0, alpha: 1), CGColor(gray: 0.5, alpha: 1), CGColor(gray: 1, alpha: 1)] as CFArray, locations: [0, 0.45, 1]) else { return i }
        m.setFillColor(gray: 1, alpha: 1); m.fill(CGRect(x: 0, y: 0, width: w, height: h))
        m.setBlendMode(.multiply)
        for (a, b) in [(CGPoint(x: 0, y: 0), CGPoint(x: edge, y: 0)), (CGPoint(x: w, y: 0), CGPoint(x: w - edge, y: 0)), (CGPoint(x: 0, y: 0), CGPoint(x: 0, y: edge))] {
            m.drawLinearGradient(ramp, start: a, end: b, options: .drawsAfterEndLocation)
        }
        guard let mask = m.makeImage(), let c = ImageKit.context(width: i.width, height: i.height) else { return i }
        let box = CGRect(x: 0, y: 0, width: w, height: h)
        c.clip(to: box, mask: mask)
        c.draw(i, in: box)
        return c.makeImage() ?? i
    }
}
