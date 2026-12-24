import CoreGraphics
import SwiftUI

/// Puts a product photo on a canvas.
nonisolated enum ProductBuilder {
    /// Something lifted off its photo and trimmed, and the sides where the photo's own border cut it off, like the bottom of a portrait.
    struct Subject: Sendable { var image: CGImage; var cut: Edge.Set = [] }

    /// The subject of a photo. A picture that is already cut out is only trimmed.
    static func subject(_ image: CGImage) throws -> Subject {
        let whole = ImageKit.isCutout(image) ? image : try OnDeviceAI.removeBackground(image)
        guard let r = ImageKit.opaqueBounds(whole), let t = whole.cropping(to: r), t.width > 8, t.height > 8 else { throw AppError("Nothing in this picture stands out enough to cut out.") }
        return Subject(image: t, cut: cutSides(whole, r))
    }

    /// A side counts when the subject runs into it along a good part of its length. A fingertip at the border doesn't.
    static func cutSides(_ i: CGImage, _ r: CGRect) -> Edge.Set {
        let w = Double(i.width), h = Double(i.height), near = max(2, 0.005 * max(w, h))
        func share(_ strip: CGRect) -> Double {
            guard let s = i.cropping(to: strip.integral) else { return 0 }
            let across = strip.width > strip.height, n = 64
            var px = [UInt8](repeating: 0, count: n)
            px.withUnsafeMutableBytes { p in
                let c = CGContext(data: p.baseAddress, width: across ? n : 1, height: across ? 1 : n, bitsPerComponent: 8, bytesPerRow: across ? n : 1, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
                c?.draw(s, in: CGRect(x: 0, y: 0, width: across ? n : 1, height: across ? 1 : n))
            }
            return Double(px.count { $0 > 110 }) / Double(n)
        }
        var out: Edge.Set = []
        if r.minX <= near, share(CGRect(x: 0, y: r.minY, width: near, height: r.height)) > 0.22 { out.insert(.leading) }
        if r.maxX >= w - near, share(CGRect(x: w - near, y: r.minY, width: near, height: r.height)) > 0.22 { out.insert(.trailing) }
        if r.minY <= near, share(CGRect(x: r.minX, y: 0, width: r.width, height: near)) > 0.22 { out.insert(.top) }
        if r.maxY >= h - near, share(CGRect(x: r.minX, y: h - near, width: r.width, height: near)) > 0.22 { out.insert(.bottom) }
        return out
    }

    /// A product in a canvas. On a studio backdrop or with a 3D shadow it stands near the bottom, otherwise it sits in the middle.
    /// With `pin`, sides that the photo cut off lie flush with the edge of the canvas, so nothing ends in mid-air.
    static func project(_ product: Subject, name: String, canvas: CGSize, background: Fill, margin: Double = 0.12, shadow: ShadowStyle = ShadowStyle(), pin: Bool = true) throws -> Project {
        var p = Project(name: name, width: canvas.width, height: canvas.height, background: background)
        let cut = pin ? product.cut : [], wide = cut.isSuperset(of: [.leading, .trailing]), tall = cut.isSuperset(of: [.top, .bottom])
        let across = cut.isDisjoint(with: [.leading, .trailing]) ? 2.0 : 1, down = cut.isDisjoint(with: [.top, .bottom]) ? 2.0 : 1
        let w = Double(product.image.width), h = Double(product.image.height)
        let k = wide || tall ? max(wide ? canvas.width / w : 0, tall ? canvas.height / h : 0) : min(canvas.width * (1 - across * margin) / w, canvas.height * (1 - down * margin) / h)
        var l = Layer(name: name, content: .image(try AssetStore.save(product.image)), center: CGPoint(x: canvas.width / 2, y: canvas.height / 2), size: CGSize(width: w * k, height: h * k))
        guard cut.isEmpty else {
            // What doesn't fit runs out on the side that was cut off anyway.
            func middle(_ length: Double, _ room: Double, _ first: Bool, _ last: Bool) -> Double {
                first == last ? room / 2 : last ? max(room - length, room * margin) + length / 2 : min(length, room * (1 - margin)) - length / 2
            }
            l.center = CGPoint(x: middle(l.size.width, canvas.width, cut.contains(.leading), cut.contains(.trailing)), y: middle(l.size.height, canvas.height, cut.contains(.top), cut.contains(.bottom)))
            // It doesn't stand on anything, so it has no shadow on the floor.
            if shadow.mode != .soft3D { l.shadow = shadow }
            p.layers = [l]
            return p
        }
        let studio: Bool = if case .image = background { true } else { false }
        if studio || shadow.mode == .soft3D { l.center.y = min(canvas.height * (studio ? 0.86 : 1 - margin), canvas.height) - l.size.height / 2 }
        l.shadow = shadow
        p.layers = [l]
        return p
    }

    static var floorShadow: ShadowStyle { var s = ShadowStyle(); s.mode = .soft3D; return s }
}
