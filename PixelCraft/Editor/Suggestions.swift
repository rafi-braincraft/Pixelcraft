import SwiftUI

/// One-tap ideas for what is selected, above the strip of tools.
struct SuggestionBar: View {
    let model: EditorModel
    private struct Idea: Identifiable { var title: String, symbol: String, act: () -> Void; var id: String { title } }

    var body: some View {
        let all = model.selected.map(ideas) ?? ideas
        if !all.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(all) { i in
                        Button { i.act(); Haptics.tap() } label: {
                            HStack(spacing: 6) { Image(systemName: i.symbol).foregroundStyle(Color.accentColor); Text(i.title) }
                                .font(.footnote.weight(.medium)).lineLimit(1).padding(.horizontal, 12).frame(height: 32).background(Color(.secondarySystemGroupedBackground), in: Capsule())
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 12)
            }
            .frame(height: 44).id(model.selection)
        }
    }

    private var isWhite: Bool { model.project.background == .color(.white) }
    private var white: Idea { Idea(title: "White background", symbol: "square.fill") { model.change { $0.background = .color(.white) } } }

    /// For the design as a whole.
    private var ideas: [Idea] {
        let p = model.project
        var out: [Idea] = []
        if p.layers.isEmpty { return [Idea(title: "Add something", symbol: "plus") { model.panel = .add }, Idea(title: "Add text", symbol: "textformat") { model.addText() }] }
        if !isWhite { out.append(white) }
        if p.background != .transparent { out.append(Idea(title: "No background", symbol: "square.dashed") { model.change { $0.background = .transparent } }) }
        if !p.layers.contains(where: \.isText) { out.append(Idea(title: "Add text", symbol: "textformat") { model.addText() }) }
        if p.pages == 1 {
            if p.width != p.height { out.append(Idea(title: "Make it square", symbol: "square") { model.resize(to: CGSize(width: 1080, height: 1080), scaling: true) }) }
            if abs(p.width / p.height - 9.0 / 16) > 0.01 { out.append(Idea(title: "Make it a story", symbol: "rectangle.portrait") { model.resize(to: CGSize(width: 1080, height: 1920), scaling: true) }) }
        }
        return out
    }

    private func ideas(_ l: Layer) -> [Idea] {
        let p = model.project, box = l.bounds, top = p.layers.last?.id == l.id, middle = CGPoint(x: p.width / 2, y: p.height / 2)
        var out: [Idea] = []
        if let t = l.text {
            out.append(Idea(title: t.allCaps ? "Normal letters" : "All caps", symbol: "textformat.size.larger") { model.editText { $0.allCaps.toggle() } })
            if case .color(let b) = p.background, t.gradient == nil, t.background == nil, abs(b.luminance - t.color.luminance) < 0.25 { out.append(Idea(title: "Easier to read", symbol: "eye") { model.editText { $0.color = b.luminance > 0.5 ? .black : .white } }) }
            if box.width < p.width * 0.8 || box.width > p.width { out.append(Idea(title: "Fit the width", symbol: "arrow.left.and.right") { model.edit { $0.scale(by: p.width * 0.88 / max(box.width, 1)); $0.center.x = middle.x } }) }
        } else if let a = l.imageAsset {
            if a.hasSuffix(".png") {
                if !l.outline.enabled { out.append(Idea(title: "White outline", symbol: "circle.dashed") { model.edit { $0.outline.enabled = true; $0.outline.color = .white } }) }
                if l.shadow.mode == .none { out.append(Idea(title: "3D shadow", symbol: "sun.max") { model.edit { $0.shadow.mode = .soft3D } }) }
                if !isWhite { out.append(white) }
            } else {
                out.append(Idea(title: "Cut out", symbol: "person.and.background.dotted") { Task { await model.cutOut(l.id) } })
                if box.width < p.width - 2 || box.height < p.height - 2 {
                    out.append(Idea(title: "Fill the canvas", symbol: "arrow.up.left.and.arrow.down.right") { model.edit { $0.scale(by: max(p.width / max(l.size.width, 1), p.height / max(l.size.height, 1))); $0.center = middle; $0.rotation = 0 } })
                    if l.cornerRadius < 0.05 { out.append(Idea(title: "Round the corners", symbol: "app") { model.edit { $0.cornerRadius = 0.1 } }) }
                }
                if l.cornerRadius < 0.5 || abs(l.size.width - l.size.height) > 1 { out.append(Idea(title: "Make a circle", symbol: "circle") { model.edit { $0.becomeCircle() } }) }
            }
        }
        if abs(l.center.x - middle.x) > p.width * 0.01 || abs(l.center.y - middle.y) > p.height * 0.01 { out.append(Idea(title: "Centre it", symbol: "dot.squareshape") { model.edit { $0.center = middle } }) }
        if p.layers.count > 1 { out.append(top ? Idea(title: "Send to back", symbol: "square.3.layers.3d.bottom.filled") { model.order(.back) } : Idea(title: "Bring to front", symbol: "square.3.layers.3d.top.filled") { model.order(.front) }) }
        return out
    }
}

nonisolated extension Layer {
    /// Crops a picture to the square in its middle and rounds that all the way.
    mutating func becomeCircle() {
        let c = crop ?? CGRect(x: 0, y: 0, width: 1, height: 1), side = min(size.width, size.height)
        let w = c.width * side / max(size.width, 1), h = c.height * side / max(size.height, 1)
        crop = CGRect(x: c.midX - w / 2, y: c.midY - h / 2, width: w, height: h)
        size = CGSize(width: side, height: side)
        cornerRadius = 0.5
    }
}
