import SwiftUI

/// What the template screen starts with.
struct TemplateBrowse: Hashable { var category: String?, search = "" }

/// A template in a list: a built-in design, one of the first ten templates or one the user saved.
struct TemplateItem: Identifiable {
    enum Source { case design(Design), project(Project) }
    let source: Source
    init(_ d: Design) { source = .design(d) }
    init(_ p: Project) { source = .project(p) }

    var id: String { switch source { case .design(let d): d.id; case .project(let p): p.id.uuidString } }
    var name: String { switch source { case .design(let d): d.name; case .project(let p): p.name } }
    /// What favourites are stored under. The first ten get a new id each launch, so their name counts.
    var key: String { switch source { case .design(let d): d.id; case .project(let p): p.name } }
    var category: String? { switch source { case .design(let d): d.category; case .project(let p): p.templateCategory } }
    var pages: Int { switch source { case .design(let d): d.format.pages; case .project(let p): p.pages } }
    var animated: Bool { switch source { case .design(let d): d.animated; case .project(let p): p.isAnimated } }
    /// The shape of one page.
    var page: CGSize { switch source { case .design(let d): CGSize(width: d.format.size.width / Double(d.format.pages), height: d.format.size.height); case .project(let p): CGSize(width: p.width / Double(p.pages), height: p.height) } }
    /// The canvas shape in words, for a built-in design.
    var format: TemplateFormat? { if case .design(let d) = source { d.format } else { nil } }
    /// Fills the tile until the picture is there.
    var tint: Color { if case .design(let d) = source { d.tint.color } else { Color(.secondarySystemBackground) } }
    var isMine: Bool { if case .project(let p) = source { ProjectStore.shared.templates.contains { $0.id == p.id } } else { false } }

    func matches(_ search: String) -> Bool { switch source { case .design(let d): d.matches(search); case .project(let p): "\(p.name) \(p.templateCategory ?? "")".localizedCaseInsensitiveContains(search) } }
    func project() -> Project { switch source { case .design(let d): d.project().fresh(); case .project(let p): p.fresh() } }
    var ready: UIImage? { if case .design(let d) = source { TemplatePictures.ready(d) } else { nil } }
    func picture() async -> UIImage? { switch source { case .design(let d): await TemplatePictures.picture(d); case .project(let p): await TemplateLibrary.picture(p) } }
}

extension TemplateLibrary {
    static let mine = "My Templates", favourites = "Favourites"
    /// Categories with something in them.
    static func shelves(_ store: ProjectStore, _ settings: AppSettings) -> [String] {
        (settings.favouriteTemplates.isEmpty ? [] : [favourites]) + (store.templates.isEmpty ? [] : [mine]) + Briefs.categories
    }
    private static let grouped = Dictionary(grouping: Briefs.designs.map { TemplateItem($0) } + shared.map { TemplateItem($0) }, by: { $0.category ?? "" })
    private static let everything = Briefs.categories.flatMap { grouped[$0] ?? [] }
    static func items(in category: String?, _ store: ProjectStore, _ settings: AppSettings) -> [TemplateItem] {
        let own = store.templates.map { TemplateItem($0) }
        switch category {
        case nil: return own + everything
        case mine: return own
        case favourites:
            let liked = settings.favouriteTemplates, all = Dictionary((everything + own).map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
            return liked.reversed().compactMap { all[$0] }
        case let c?: return grouped[c] ?? []
        }
    }
    /// One template of every category, others each day.
    static let picks: [TemplateItem] = {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        return Briefs.categories.enumerated().compactMap { n, c in grouped[c].flatMap { $0.isEmpty ? nil : $0[(day * 7 + n) % $0.count] } }
    }()
}

/// All templates: a shelf for every category, or everything of one kind side by side.
struct TemplatesScreen: View {
    @Environment(AppModel.self) private var app
    @State private var settings = AppSettings.shared
    @State private var store = ProjectStore.shared
    @State private var category: String?
    @State private var search: String
    @State private var format: TemplateFormat?
    @State private var moving = false
    @State private var width = 0.0

    init(_ start: TemplateBrowse) { _category = State(initialValue: start.category); _search = State(initialValue: start.search) }

    var body: some View {
        let shelves = TemplateLibrary.shelves(store, settings), words = search.trimmingCharacters(in: .whitespaces)
        ScrollView {
            if category == nil, words.isEmpty, format == nil, !moving {
                LazyVStack(alignment: .leading, spacing: 24) { ForEach(shelves, id: \.self) { shelf($0) } }.padding(.vertical, 12)
            } else {
                let found = TemplateLibrary.items(in: category, store, settings).filter { (words.isEmpty || $0.matches(words)) && (format == nil || $0.format == format) && (!moving || $0.animated) }
                if found.isEmpty { ContentUnavailableView("No templates", systemImage: "square.on.square.dashed", description: Text("Try another word, category or shape.")).padding(.top, 60) } else { wall(found) }
            }
        }
        // An empty scroll view is only as wide as its content, which waits for the width.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
        .safeAreaInset(edge: .top, spacing: 0) { ScrollViewReader { r in ChipRow(items: shelves, title: { $0 }, selection: $category).padding(.vertical, 8).background(.bar).onAppear { if let category { r.scrollTo(category, anchor: .center) } }.onChange(of: category) { if let category { withAnimation { r.scrollTo(category, anchor: .center) } } } } }
        .navigationTitle("Templates").navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Birthday, coffee, story")
        .scrollDismissesKeyboard(.immediately)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Shape", selection: $format) {
                        Text("Every shape").tag(TemplateFormat?.none)
                        ForEach(TemplateFormat.allCases) { Text($0.rawValue).tag(TemplateFormat?.some($0)) }
                    }
                    Toggle("Only animated", systemImage: "play.circle", isOn: $moving)
                } label: { Image(systemName: format == nil && !moving ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill") }.accessibilityLabel("Filter")
            }
        }
    }

    private func shelf(_ c: String) -> some View {
        let items = TemplateLibrary.items(in: c, store, settings)
        return VStack(alignment: .leading, spacing: 10) {
            Button { category = c } label: {
                HStack(spacing: 6) { Text(c).font(.title3.weight(.bold)); Text("\(items.count)").font(.subheadline).foregroundStyle(.secondary); Spacer(); Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(.tertiary) }.padding(.horizontal).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityHint("Shows all of them")
            TemplateStrip(items: items)
        }
    }

    /// Columns of tiles that keep the shape of their canvas.
    private func wall(_ items: [TemplateItem]) -> some View {
        let n = max(Int(width / 200), 2), gap = 12.0, w = (width - 32 - gap * Double(n - 1)) / Double(n)
        var columns = Array(repeating: [TemplateItem](), count: n), heights = Array(repeating: 0.0, count: n)
        for i in items { let c = heights.indices.min { heights[$0] < heights[$1] }!; columns[c].append(i); heights[c] += w * i.page.height / i.page.width + 40 }
        return HStack(alignment: .top, spacing: gap) {
            if w > 40 { ForEach(columns.indices, id: \.self) { c in LazyVStack(spacing: 14) { ForEach(columns[c]) { i in TemplateTile(item: i, box: CGSize(width: w, height: w * i.page.height / i.page.width)) { app.openEditor(i.project()) } } } } }
        }.padding(.horizontal, 16).padding(.vertical, 12)
    }
}

/// Templates in one line, all of the same height.
struct TemplateStrip: View {
    let items: [TemplateItem]
    var height = 176.0
    @Environment(AppModel.self) private var app
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) { ForEach(items) { i in TemplateTile(item: i, box: CGSize(width: height * i.page.width / i.page.height, height: height)) { app.openEditor(i.project()) } } }.padding(.horizontal)
        }.frame(height: height + 24)
    }
}

struct TemplateTile: View {
    let item: TemplateItem
    let box: CGSize
    let act: () -> Void
    @State private var image: UIImage?
    var body: some View {
        let liked = AppSettings.shared.favouriteTemplates.contains(item.key)
        Button(action: act) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topLeading) {
                    item.tint
                    if let i = image ?? item.ready { Image(uiImage: i).resizable().aspectRatio(contentMode: .fill).frame(width: box.width, height: box.height, alignment: .leading).transition(.opacity) }
                }
                .frame(width: box.width, height: box.height).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.08), lineWidth: 0.5) }
                .overlay(alignment: .topTrailing) { marks.padding(6) }
                HStack(spacing: 3) { if liked { Image(systemName: "heart.fill").font(.system(size: 8)) }; Text(item.name).lineLimit(1) }.font(.caption)
            }.frame(width: box.width, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityLabel([item.name, item.format?.rawValue, item.animated ? "animated" : nil].compactMap(\.self).joined(separator: ", "))
        .contextMenu {
            Button { AppSettings.shared.toggleFavourite(template: item.key) } label: { Label(liked ? "Not a favourite" : "Favourite", systemImage: liked ? "heart.slash" : "heart") }
            if item.isMine, case .project(let p) = item.source { Button(role: .destructive) { ProjectStore.shared.deletePermanently([p.id]) } label: { Label("Delete template", systemImage: "trash") } }
        }
        .task(id: item.id) { if image == nil { let i = await item.picture(); if !Task.isCancelled { withAnimation(.easeOut(duration: 0.18)) { image = i } } } }
    }
    @ViewBuilder private var marks: some View {
        HStack(spacing: 4) {
            if item.pages > 1 { Label("\(item.pages)", systemImage: "square.on.square") }
            if item.animated { Image(systemName: "play.fill") }
        }
        .labelStyle(.titleAndIcon).font(.system(size: 10, weight: .bold)).foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 4)
        .background(.black.opacity(item.pages > 1 || item.animated ? 0.45 : 0), in: Capsule())
    }
}
