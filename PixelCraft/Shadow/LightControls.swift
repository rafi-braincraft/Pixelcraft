//
//  LightControls.swift
//  PixelCraft
//

import SwiftUI
import simd

/// Top-down light pad. The white dot is where the subject touches the ground, the sun is the light, and the grey
/// wedge shows where the shadow falls. The sun moves over the whole square, corners included; the wedge mirrors it
/// and widens as the light gets bigger.
struct LightPadView: View {
    @Binding var point: SIMD2<Float>
    var size: Float
    var move: (_ to: SIMD2<Float>, _ ended: Bool) -> Void

    /// It points away from the light, its length (in pad units) is 0.6 x the light's distance from the centre, and its
    /// arc keeps a constant length that grows with the light size, so a far light gives a long, narrow wedge.
    static func wedge(for p: SIMD2<Float>, size: Float) -> (direction: SIMD2<Float>, length: Float, halfAngle: Float) {
        let r = simd_length(p)
        guard r > 0.02 else { return (.zero, 0, 0) }
        let length = 0.6 * r
        let arc = 0.65 + 0.19 * min(max(size, 0), 1)
        return (-p / r, length, min(arc / length, 1.4))
    }

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let reach = min(geo.size.width, geo.size.height) / 2 - 24
            let wedge = Self.wedge(for: point, size: size)
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(white: 0.17))
                if wedge.length > 0 {
                    let shape = WedgeShape(center: center, direction: wedge.direction, radius: CGFloat(wedge.length) * reach, halfAngle: CGFloat(wedge.halfAngle))
                    // Fill plus a same-colour round-joined stroke: a wedge with rounded corners.
                    shape.fill(Color(white: 0.66))
                    shape.stroke(Color(white: 0.66), style: StrokeStyle(lineWidth: 12, lineJoin: .round))
                }
                Circle().fill(.white).frame(width: 14, height: 14).position(center)
                SunHandle(diameter: 42).position(x: center.x + CGFloat(point.x) * reach, y: center.y + CGFloat(point.y) * reach)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { move(at($0.location, center, reach), false) }.onEnded { move(at($0.location, center, reach), true) })
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Light position")
        .accessibilityValue(String(format: "x %.1f, toward camera %.1f", point.x, point.y))
    }

    private func at(_ p: CGPoint, _ center: CGPoint, _ reach: CGFloat) -> SIMD2<Float> {
        simd_clamp(SIMD2(Float((p.x - center.x) / reach), Float((p.y - center.y) / reach)), SIMD2(repeating: -1), SIMD2(repeating: 1))
    }
}

/// Vertical light-size slider: top is a big light (soft shadow), bottom a small one (hard shadow).
struct LightSizeSlider: View {
    @Binding var value: Float
    var move: (_ to: Float, _ ended: Bool) -> Void

    var body: some View {
        GeometryReader { geo in
            let inset: CGFloat = 32
            let track = max(geo.size.height - inset * 2, 1)
            ZStack {
                Capsule().fill(Color(white: 0.17))
                VStack {
                    Image(systemName: "sun.max.fill").font(.system(size: 15))
                    Spacer()
                    Image(systemName: "sun.min").font(.system(size: 11))
                }
                .foregroundStyle(.gray).padding(.vertical, 10)
                SunHandle(diameter: 36).position(x: geo.size.width / 2, y: inset + track * CGFloat(1 - value))
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { move(at($0.location.y, inset, track), false) }.onEnded { move(at($0.location.y, inset, track), true) })
        }
        .accessibilityElement()
        .accessibilityLabel("Light size")
        .accessibilityValue("\(Int(value * 100)) percent")
        .accessibilityAdjustableAction { d in move(min(max(value + (d == .increment ? 0.1 : -0.1), 0), 1), true) }
    }

    private func at(_ y: CGFloat, _ inset: CGFloat, _ track: CGFloat) -> Float { Float(1 - min(max((y - inset) / track, 0), 1)) }
}

/// The light knob: a sun.
struct SunHandle: View {
    var diameter: CGFloat
    var body: some View {
        Circle().fill(.black).frame(width: diameter, height: diameter)
            .overlay { Image(systemName: "sun.max").font(.system(size: diameter * 0.42)).foregroundStyle(.white) }
            .shadow(color: .black.opacity(0.4), radius: 3)
    }
}

struct WedgeShape: Shape {
    var center: CGPoint
    var direction: SIMD2<Float>
    var radius: CGFloat
    var halfAngle: CGFloat

    func path(in rect: CGRect) -> Path {
        let angle = atan2(CGFloat(direction.y), CGFloat(direction.x))
        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius,
                    startAngle: .radians(angle - halfAngle), endAngle: .radians(angle + halfAngle), clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// Shown behind a transparent backdrop.
struct Checkerboard: View {
    var square: CGFloat = 12

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.92)))
            let cols = Int(size.width / square) + 1, rows = Int(size.height / square) + 1
            for r in 0..<rows {
                for c in 0..<cols where (r + c).isMultiple(of: 2) {
                    let rect = CGRect(x: CGFloat(c) * square, y: CGFloat(r) * square, width: square, height: square)
                    ctx.fill(Path(rect), with: .color(Color(white: 0.8)))
                }
            }
        }
    }
}

/// Everything that shapes a 3D shadow: ready-made lights, the light pad with its size slider, and finer controls.
/// `change` gets the edit and whether the control was let go.
struct LightControls: View {
    let style: ShadowStyle
    var busy = false
    let change: (_ ended: Bool, _ edit: @escaping (inout ShadowStyle) -> Void) -> Void
    @State private var more = false
    /// The light the "auto" preset found, so the sun sits where the light is.
    var found: SIMD2<Float>? = nil

    private var pad: SIMD2<Float> {
        guard let p = style.preset.flatMap(Shadow3D.Light.Preset.init) else { return SIMD2(Float(style.padX), Float(style.padY)) }
        return p == .auto ? found ?? p.pad(estimate: nil) : p.pad(estimate: nil)
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(Shadow3D.Light.Preset.allCases, id: \.self) { p in
                    let on = style.preset == p.rawValue
                    Button(p.rawValue.capitalized) { change(true) { $0.preset = p.rawValue } }
                        .font(.footnote.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 34)
                        .background(on ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule()).foregroundStyle(on ? .white : .primary).buttonStyle(.plain)
                }
                Button { withAnimation { more.toggle() } } label: { Image(systemName: "slider.horizontal.3").frame(width: 38, height: 34).background(more ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule()).foregroundStyle(more ? .white : .primary) }
                    .buttonStyle(.plain).accessibilityLabel("More shadow controls")
            }
            if more {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 6) {
                        row("Light height", \.height, 0.1...2); row("Lift", \.lift, 0...0.5); row("Darkness", \.darkness, 0.5...3); row("Strength", \.strength, 0...1)
                        SwatchRow(title: "Colour", selected: style.color) { c in change(true) { $0.color = c } }
                    }
                }
            } else {
                HStack(spacing: 12) {
                    LightPadView(point: Binding(get: { pad }, set: { _ in }), size: Float(style.lightSize), move: { p, ended in
                        change(ended) { $0.preset = nil; $0.padX = Double(p.x); $0.padY = Double(p.y) }
                    })
                    LightSizeSlider(value: Binding(get: { Float(style.lightSize) }, set: { _ in }), move: { v, ended in change(ended) { $0.lightSize = Double(v) } }).frame(width: 52)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Drag the sun").font(.footnote.weight(.semibold))
                        Text("Seen from above. The white dot is your product. A bigger sun gives a softer shadow.").font(.caption2).foregroundStyle(.secondary)
                        Spacer()
                        if busy { ProgressView().controlSize(.small) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.frame(maxHeight: 190)
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 12)
    }

    private func row(_ t: String, _ k: WritableKeyPath<ShadowStyle, Double>, _ r: ClosedRange<Double>) -> some View {
        LabeledSlider(title: t, value: Binding(get: { style[keyPath: k] }, set: { v in change(false) { $0[keyPath: k] = v } }), range: r, format: { String(format: "%.2f", $0) }) { if !$0 { change(true) { _ in } } }
    }
}
