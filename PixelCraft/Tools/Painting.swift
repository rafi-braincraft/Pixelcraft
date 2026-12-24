import SwiftUI

/// One brush stroke over a picture, in units of its width and height.
nonisolated struct Stroke2D: Hashable, Sendable {
    var points: [CGPoint]
    /// Part of the picture's shorter side.
    var width: Double
    /// Takes paint away instead.
    var erase = false
}

nonisolated enum Painting {
    static func draw(_ strokes: [Stroke2D], size: CGSize, in c: CGContext, paint: CGColor, clear: Bool) {
        let short = min(size.width, size.height)
        c.setLineCap(.round); c.setLineJoin(.round)
        for s in strokes {
            guard let first = s.points.first else { continue }
            c.setBlendMode(s.erase && clear ? .clear : .normal)
            c.setStrokeColor(s.erase && !clear ? CGColor(gray: 0, alpha: 1) : paint)
            c.setLineWidth(s.width * short)
            c.beginPath()
            c.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
            for p in s.points.dropFirst() { c.addLine(to: CGPoint(x: p.x * size.width, y: p.y * size.height)) }
            if s.points.count == 1 { c.addLine(to: CGPoint(x: first.x * size.width + 0.1, y: first.y * size.height)) }
            c.strokePath()
        }
        c.setBlendMode(.normal)
    }

    /// The strokes as a black and white picture. `base` is what they are painted onto. `soft` is in pixels.
    static func mask(_ strokes: [Stroke2D], width: Int, height: Int, over base: CGImage? = nil, soft: Double = 0) -> CGImage? {
        guard let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        let box = CGRect(x: 0, y: 0, width: width, height: height)
        c.setFillColor(gray: 0, alpha: 1); c.fill(box)
        if let base { c.draw(base, in: box) }
        c.translateBy(x: 0, y: Double(height)); c.scaleBy(x: 1, y: -1)
        draw(strokes, size: box.size, in: c, paint: CGColor(gray: 1, alpha: 1), clear: false)
        guard let made = c.makeImage(), soft > 0, base == nil || !strokes.isEmpty else { return c.makeImage() }
        var out = CIImage(cgImage: made).clampedToExtent().applyingGaussianBlur(sigma: soft).cropped(to: box)
        if base != nil {
            // Only the strokes get a soft rim. An edge that was found by itself stays as fine as it is.
            c.setFillColor(gray: 0, alpha: 1); c.fill(box)
            let room = soft * 6 / Double(min(width, height))
            draw(strokes.map { Stroke2D(points: $0.points, width: $0.width + room) }, size: box.size, in: c, paint: CGColor(gray: 1, alpha: 1), clear: false)
            guard let near = c.makeImage() else { return made }
            out = out.applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: CIImage(cgImage: made), kCIInputMaskImageKey: CIImage(cgImage: near)])
        }
        return ImageKit.ciContext.createCGImage(out, from: box, format: .L8, colorSpace: CGColorSpaceCreateDeviceGray())
    }
}

/// A picture to paint on with one finger. Two fingers zoom and move it.
struct PaintView<Under: View>: View {
    let size: CGSize
    @Binding var strokes: [Stroke2D]
    var brush: Double
    var erase = false
    var color = Color.red
    /// Painting is off when this is set; it gets taps instead, in units of the picture.
    var tapped: ((CGPoint) -> Void)? = nil
    var finished: () -> Void = {}
    @ViewBuilder var under: () -> Under
    @State private var live: Stroke2D?
    @State private var zoom = 1.0
    @State private var pan = CGSize.zero

    var body: some View {
        GeometryReader { geo in
            let fit = fitted(size, in: geo.size), w = fit.width * zoom, h = fit.height * zoom, origin = CGPoint(x: (geo.size.width - w) / 2 + pan.width, y: (geo.size.height - h) / 2 + pan.height)
            ZStack(alignment: .topLeading) {
                under().frame(width: w, height: h)
                    .overlay {
                        Canvas { ctx, s in
                            ctx.withCGContext { Painting.draw(strokes + (live.map { [$0] } ?? []), size: s, in: $0, paint: UIColor(color).cgColor, clear: true) }
                        }.opacity(0.5).allowsHitTesting(false)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .offset(x: origin.x, y: origin.y)
                PaintTouches(tapOnly: tapped != nil) { p, state in
                    let u = CGPoint(x: (p.x - origin.x) / w, y: (p.y - origin.y) / h)
                    if let tapped { if state == .ended, (0...1).contains(u.x), (0...1).contains(u.y) { tapped(u) }; return }
                    switch state {
                    case .began: live = Stroke2D(points: [u], width: brush / zoom, erase: erase)
                    case .changed: live?.points.append(u)
                    case .ended: if let s = live { strokes.append(s); live = nil; finished() }
                    default: live = nil
                    }
                } move: { factor, by, done in
                    zoom = min(max(zoom * factor, 1), 6)
                    pan = zoom == 1 ? .zero : CGSize(width: pan.width + by.x, height: pan.height + by.y)
                    if done, zoom < 1.02 { withAnimation(.snappy) { zoom = 1; pan = .zero } }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .clipped()
    }
}

private struct PaintTouches: UIViewRepresentable {
    let tapOnly: Bool
    let draw: (CGPoint, UIGestureRecognizer.State) -> Void
    let move: (Double, CGPoint, Bool) -> Void
    func makeCoordinator() -> Hands { Hands() }
    func makeUIView(context: Context) -> UIView {
        let v = UIView(), h = context.coordinator
        let one = UILongPressGestureRecognizer(target: h, action: #selector(Hands.one))
        one.minimumPressDuration = 0.03
        one.allowableMovement = 10_000
        let two = UIPanGestureRecognizer(target: h, action: #selector(Hands.two)), pinch = UIPinchGestureRecognizer(target: h, action: #selector(Hands.pinch))
        two.minimumNumberOfTouches = 2
        for g in [one, two, pinch] as [UIGestureRecognizer] { g.delegate = h; v.addGestureRecognizer(g) }
        return v
    }
    func updateUIView(_ v: UIView, context: Context) { context.coordinator.view = self }

    final class Hands: NSObject, UIGestureRecognizerDelegate {
        var view: PaintTouches?
        private var stopped = false
        func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool { true }
        @objc func one(_ g: UILongPressGestureRecognizer) {
            if g.state == .began { stopped = false }
            // A second finger means zooming, so the stroke is dropped.
            if g.numberOfTouches > 1, !stopped { stopped = true; view?.draw(.zero, .cancelled) }
            if !stopped { view?.draw(g.location(in: g.view), g.state) }
        }
        @objc func two(_ g: UIPanGestureRecognizer) { view?.move(1, g.translation(in: g.view), g.state == .ended); g.setTranslation(.zero, in: g.view) }
        @objc func pinch(_ g: UIPinchGestureRecognizer) { view?.move(g.scale, .zero, g.state == .ended); g.scale = 1 }
    }
}

struct BrushRow: View {
    @Binding var size: Double
    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(.secondary).frame(width: 7, height: 7)
            Slider(value: $size, in: 0.012...0.25).accessibilityLabel("Brush size")
            Circle().fill(.secondary).frame(width: 20, height: 20)
        }
    }
}
