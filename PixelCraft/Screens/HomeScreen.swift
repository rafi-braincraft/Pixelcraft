import SwiftUI

struct HomeScreen: View {
    @Environment(AppModel.self) private var app
    @State private var settings = AppSettings.shared
    @State private var store = ProjectStore.shared
    @State private var search = ""
    @State private var category: String?
    @State private var choosing = false

    /// The user's own and one of every category, or what was searched for.
    private var templates: [TemplateItem] {
        if !search.isEmpty { return TemplateLibrary.items(in: nil, store, settings).filter { $0.matches(search) } }
        return category == nil ? store.templates.prefix(6).map { TemplateItem($0) } + TemplateLibrary.picks : TemplateLibrary.items(in: category, store, settings)
    }
    /// A tool that is used often but isn't pinned yet.
    private var suggestion: ToolID? { settings.toolUseCounts.filter { $0.value >= 4 && !settings.pinnedTools.contains($0.key) && !settings.dismissedPinSuggestions.contains($0.key) }.max { $0.value < $1.value }.flatMap { ToolID(rawValue: $0.key) } }

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 26) {
                    if search.isEmpty {
                        if let s = suggestion { pinHint(s) }
                        let pins = settings.pinnedTools.compactMap(ToolID.init(rawValue:))
                        section("Pinned") { LazyVGrid(columns: Self.columns, spacing: 12) { ForEach(pins) { ToolCard(tool: $0) }; chooser } }
                        let recent = settings.recentTools.compactMap(ToolID.init(rawValue:)).filter { !pins.contains($0) }
                        if !recent.isEmpty { section("Recent") { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 14) { ForEach(recent) { small($0) } }.padding(.horizontal) }.padding(.horizontal, -16) } }
                    }
                    let shown = templates
                    if !shown.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Button { app.browse = TemplateBrowse(category: search.isEmpty ? category : nil, search: search) } label: {
                                HStack(alignment: .firstTextBaseline) { Text("Templates").font(.title3.weight(.bold)); Spacer(); Text(search.isEmpty ? "See all" : "See all \(shown.count)").font(.subheadline.weight(.medium)).foregroundStyle(Color.accentColor) }.contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel("See all templates")
                            if search.isEmpty { ChipRow(items: TemplateLibrary.shelves(store, settings), title: { $0 }, selection: $category).padding(.horizontal, -16) }
                            TemplateStrip(items: shown).id(category ?? "picks").padding(.horizontal, -16)
                        }
                    }
                    ForEach(ToolCategory.allCases) { c in
                        let tools = ToolID.allCases.filter { $0.category == c && (search.isEmpty || $0.matches(search)) }
                        if !tools.isEmpty { section(c.rawValue) { grid(tools) } }
                    }
                    if !search.isEmpty, shown.isEmpty, !ToolID.allCases.contains(where: { $0.matches(search) }) { ContentUnavailableView.search(text: search) }
                }.padding(.horizontal).padding(.vertical, 12)
            }
            .navigationTitle("PixelCraft")
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tools and templates")
            .sheet(isPresented: $choosing) { PinSheet() }
            .navigationDestination(item: $app.browse) { TemplatesScreen($0) }
        }
    }

    private func section<V: View>(_ title: String, @ViewBuilder _ v: () -> V) -> some View { VStack(alignment: .leading, spacing: 12) { Text(title).font(.title3.weight(.bold)); v() } }
    private static let columns = [GridItem(.adaptive(minimum: 158), spacing: 12)]
    /// Fills the last place among the pinned tools.
    private var chooser: some View {
        Button { choosing = true } label: {
            VStack(spacing: 8) { Image(systemName: "pin").font(.title3); Text("Choose tools").font(.subheadline.weight(.medium)) }.foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 118, maxHeight: .infinity)
                .background { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [6, 5])).foregroundStyle(.tertiary) }.contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private func grid(_ tools: [ToolID]) -> some View { LazyVGrid(columns: Self.columns, spacing: 12) { ForEach(tools) { ToolCard(tool: $0) } } }
    private func small(_ t: ToolID) -> some View {
        Button { app.open(t) } label: { VStack(spacing: 6) { Image(systemName: t.symbol).font(.title3).foregroundStyle(t.color).frame(width: 56, height: 56).background(t.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous)); Text(t.title).font(.caption2).lineLimit(1) }.frame(width: 72) }.buttonStyle(.plain)
    }
    private func pinHint(_ t: ToolID) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "pin").foregroundStyle(t.color)
            Text("You use \(t.title) a lot. Keep it at the top?").font(.subheadline)
            Spacer(minLength: 0)
            Button("Pin") { withAnimation { settings.togglePin(t.rawValue) } }.buttonStyle(.borderedProminent).controlSize(.small)
            Button { withAnimation { settings.dismissedPinSuggestions.append(t.rawValue) } } label: { Image(systemName: "xmark").font(.footnote) }.buttonStyle(.plain).accessibilityLabel("No thanks")
        }.padding(12).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Ticks the tools that stay at the top.
private struct PinSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = AppSettings.shared
    var body: some View {
        NavigationStack {
            List {
                ForEach(ToolCategory.allCases) { c in
                    Section(c.rawValue) {
                        ForEach(ToolID.allCases.filter { $0.category == c }) { t in
                            let on = settings.pinnedTools.contains(t.rawValue)
                            Button { settings.togglePin(t.rawValue) } label: {
                                HStack(spacing: 12) { Image(systemName: t.symbol).foregroundStyle(t.color).frame(width: 28); Text(t.title).foregroundStyle(.primary); Spacer(); Image(systemName: on ? "pin.fill" : "pin").foregroundStyle(on ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary)) }
                            }.accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
            }
            .navigationTitle("Pinned tools").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct ToolCard: View {
    let tool: ToolID
    @Environment(AppModel.self) private var app
    @State private var settings = AppSettings.shared
    var body: some View {
        let pinned = settings.pinnedTools.contains(tool.rawValue)
        Button { app.open(tool) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: tool.symbol).font(.title3).foregroundStyle(tool.color).frame(width: 40, height: 40).background(tool.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Spacer()
                    if tool.isCloud, !settings.hasCloudKey { Image(systemName: "key").font(.caption).foregroundStyle(.secondary).accessibilityLabel("Needs an API key") }
                }
                VStack(alignment: .leading, spacing: 2) { Text(tool.title).font(.subheadline.weight(.semibold)).lineLimit(1); Text(tool.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading) }
            }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu { Button { settings.togglePin(tool.rawValue) } label: { Label(pinned ? "Unpin" : "Pin to the top", systemImage: pinned ? "pin.slash" : "pin") } }
    }
}

extension TemplateLibrary {
    /// Built once; the ids stay the same while the app runs.
    static let shared: [Project] = builtIn()
    private static var pictures: [UUID: UIImage] = [:]
    static func picture(_ p: Project) async -> UIImage? {
        if let i = pictures[p.id] ?? ProjectStore.shared.thumbnail(p) { return i }
        // Empty photo slots get a plain shadow here, so that the home screen doesn't wait for the shadow model.
        var plain = p
        for i in plain.layers.indices where plain.layers[i].shadow.mode == .soft3D && plain.layers[i].imageAsset == placeholderID { plain.layers[i].shadow.mode = .drop }
        let made = await CanvasRenderer.thumbnail(plain, maxSide: 420 * Double(p.pages)).map { UIImage(cgImage: $0) }
        pictures[p.id] = made
        return made
    }
}

extension Project {
    /// A new project made from a template.
    func fresh() -> Project {
        var p = self
        p.id = UUID(); p.isTemplate = false; p.templateCategory = nil; p.created = Date(); p.modified = Date(); p.folderID = nil
        for i in p.layers.indices { p.layers[i].id = UUID() }
        return p
    }
}
