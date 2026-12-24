import SwiftUI

struct ProjectsScreen: View {
    var body: some View { NavigationStack { ProjectGrid(folder: nil).navigationDestination(for: Folder.self) { ProjectGrid(folder: $0) } } }
}

private struct ProjectGrid: View {
    let folder: Folder?
    @Environment(AppModel.self) private var app
    @State private var store = ProjectStore.shared
    @State private var selecting = false
    @State private var chosen = Set<UUID>()
    @State private var naming: Naming?
    @State private var name = ""
    @State private var moving = false
    @State private var search = ""
    private enum Naming: Identifiable { case folder, rename(Folder), project(Project); var id: String { switch self { case .folder: "new"; case .rename(let f): f.id.uuidString; case .project(let p): p.id.uuidString } } }

    private var projects: [Project] {
        let all = search.isEmpty ? store.projects(in: folder?.id) : store.activeProjects.filter { $0.name.localizedCaseInsensitiveContains(search) }
        return all.sorted { $0.modified > $1.modified }
    }

    var body: some View {
        let shown = projects
        ScrollView {
            if folder == nil, search.isEmpty, !store.folders.isEmpty, !selecting {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 158), spacing: 12)], spacing: 12) {
                    ForEach(store.folders) { f in
                        NavigationLink(value: f) {
                            HStack(spacing: 12) { Image(systemName: "folder.fill").foregroundStyle(Color.accentColor); VStack(alignment: .leading) { Text(f.name).font(.subheadline.weight(.semibold)).lineLimit(1); Text("\(store.projects(in: f.id).count)").font(.caption).foregroundStyle(.secondary) }; Spacer(minLength: 0) }
                                .padding(12).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }.buttonStyle(.plain).contextMenu { folderMenu(f) }
                    }
                }.padding(.horizontal).padding(.top, 8)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 158), spacing: 14)], spacing: 18) { ForEach(shown) { p in tile(p) } }.padding()
        }
        .overlay { if shown.isEmpty, folder != nil || store.folders.isEmpty || !search.isEmpty { if search.isEmpty { ContentUnavailableView { Label("No designs yet", systemImage: "square.on.square") } description: { Text("Everything you make in the editor is kept here.") } actions: { Button("Start with a blank canvas") { app.open(.blank) }.buttonStyle(.borderedProminent) } } else { ContentUnavailableView.search(text: search) } } }
        .navigationTitle(folder.map { f in store.folders.first { $0.id == f.id }?.name ?? f.name } ?? "Projects")
        .searchable(text: $search, prompt: "Projects")
        .toolbar {
            if selecting { ToolbarItem(placement: .topBarLeading) { Button("Done") { selecting = false; chosen = [] } }; ToolbarItem(placement: .topBarTrailing) { Button(chosen.count == shown.count ? "None" : "All") { chosen = chosen.count == shown.count ? [] : Set(shown.map(\.id)) } } } else {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { selecting = true } label: { Label("Select", systemImage: "checkmark.circle") }.disabled(shown.isEmpty)
                        if folder == nil { Button { name = ""; naming = .folder } label: { Label("New folder", systemImage: "folder.badge.plus") } } else if let folder { folderMenu(folder) }
                    } label: { Image(systemName: "ellipsis.circle") }.accessibilityLabel("More")
                }
                ToolbarItem(placement: .topBarTrailing) { Button { app.open(.blank) } label: { Image(systemName: "plus") }.accessibilityLabel("New design") }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if selecting {
                HStack { action("Copy", "plus.square.on.square") { for i in chosen { _ = store.duplicate(i) } }; action("Move", "folder") { moving = true }; action("Delete", "trash", role: .destructive) { withAnimation { store.moveToTrash(Array(chosen)) }; done() } }
                    .padding(.vertical, 10).background(.bar).disabled(chosen.isEmpty)
            }
        }
        .confirmationDialog("Move to", isPresented: $moving) { if folder != nil { Button("Projects") { store.move(Array(chosen), to: nil); done() } }; ForEach(store.folders.filter { $0.id != folder?.id }) { f in Button(f.name) { store.move(Array(chosen), to: f.id); done() } }; Button("New folder") { let f = store.createFolder("New folder"); store.move(Array(chosen), to: f.id); done(); name = f.name; naming = .rename(f) } }
        .alert("Name", isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } })) {
            TextField("Name", text: $name)
            Button("Save") { let n = name.trimmingCharacters(in: .whitespaces); guard !n.isEmpty else { return }; switch naming { case .folder: _ = store.createFolder(n); case .rename(let f): store.renameFolder(f.id, to: n); case .project(let p): store.rename(p.id, to: n); case nil: break } }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func done() { selecting = false; chosen = [] }
    @ViewBuilder private func folderMenu(_ f: Folder) -> some View {
        Button { name = f.name; naming = .rename(f) } label: { Label("Rename", systemImage: "pencil") }
        Button(role: .destructive) { store.deleteFolder(f.id) } label: { Label("Remove folder, keep designs", systemImage: "folder.badge.minus") }
    }
    private func action(_ t: String, _ s: String, role: ButtonRole? = nil, _ f: @escaping () -> Void) -> some View { Button(role: role, action: f) { VStack(spacing: 4) { Image(systemName: s); Text(t).font(.caption2) }.frame(maxWidth: .infinity) } }

    private func tile(_ p: Project) -> some View {
        let on = chosen.contains(p.id)
        return Button { if selecting { if on { chosen.remove(p.id) } else { chosen.insert(p.id) } } else { app.openEditor(p) } } label: {
            VStack(alignment: .leading, spacing: 6) {
                Color(.secondarySystemBackground).aspectRatio(1, contentMode: .fit).overlay { if let i = store.thumbnail(p) { Image(uiImage: i).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 6)).padding(10) } }
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous)).overlay(alignment: .bottomTrailing) { if selecting { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(on ? Color.accentColor : .secondary).padding(8) } }
                Text(p.name).font(.subheadline.weight(.medium)).lineLimit(1)
                Text(p.modified.formatted(.relative(presentation: .named))).font(.caption).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { name = p.name; naming = .project(p) } label: { Label("Rename", systemImage: "pencil") }
            Button { _ = store.duplicate(p.id) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button { chosen = [p.id]; moving = true } label: { Label("Move", systemImage: "folder") }
            Button(role: .destructive) { withAnimation { store.moveToTrash([p.id]) } } label: { Label("Delete", systemImage: "trash") }
        }
    }
}

/// Deleted designs wait here for ten days.
struct TrashScreen: View {
    @State private var store = ProjectStore.shared
    @State private var sure = false
    var body: some View {
        List {
            ForEach(store.trashedProjects) { p in
                HStack(spacing: 12) {
                    Color(.secondarySystemBackground).frame(width: 54, height: 54).overlay { if let i = store.thumbnail(p) { Image(uiImage: i).resizable().scaledToFit() } }.clipShape(RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading) { Text(p.name); if let d = p.deletedAt { Text("\(max(Int((ProjectStore.trashDays - Date().timeIntervalSince(d) / 86400).rounded(.up)), 0)) days left").font(.caption).foregroundStyle(.secondary) } }
                    Spacer()
                    Button("Restore") { withAnimation { store.restore(p.id) } }.buttonStyle(.bordered)
                }.swipeActions { Button(role: .destructive) { store.deletePermanently([p.id]) } label: { Label("Delete now", systemImage: "trash") } }
            }
        }
        .overlay { if store.trashedProjects.isEmpty { ContentUnavailableView("Nothing deleted", systemImage: "trash", description: Text("Deleted designs stay here for ten days.")) } }
        .navigationTitle("Recently deleted").navigationBarTitleDisplayMode(.inline)
        .toolbar { if !store.trashedProjects.isEmpty { Button("Empty", role: .destructive) { sure = true } } }
        .confirmationDialog("Delete everything here for good?", isPresented: $sure, titleVisibility: .visible) { Button("Delete \(store.trashedProjects.count) designs", role: .destructive) { withAnimation { store.emptyTrash() } } }
    }
}
