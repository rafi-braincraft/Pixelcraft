import PhotosUI
import SwiftUI

struct RootView: View {
    @State private var app = AppModel()
    @State private var settings = AppSettings.shared
    @State private var arrivals = Arrivals.shared
    @State private var picking = false
    @State private var picked: PhotosPickerItem?
    @State private var wrong: String?

    var body: some View {
        TabView(selection: $app.tab) {
            Tab("Home", systemImage: "house", value: .home) { HomeScreen() }
            Tab("Projects", systemImage: "square.on.square", value: .projects) { ProjectsScreen() }
            Tab("Batch", systemImage: "square.stack.3d.up", value: .batch) { BatchScreen() }
            Tab("Library", systemImage: "photo.stack", value: .media) { LibraryScreen() }
            Tab("Settings", systemImage: "gearshape", value: .settings) { SettingsScreen() }
        }
        .fullScreenCover(item: $app.activeTool, onDismiss: { app.toolDismissed() }) { t in ToolHost(tool: t).environment(app).sheet(isPresented: keys(true)) { KeyEntrySheet() }.preferredColorScheme(settings.appearance.scheme) }
        .fullScreenCover(item: $app.editor) { s in EditorView(session: s).environment(app).sheet(isPresented: keys(false)) { KeyEntrySheet() }.preferredColorScheme(settings.appearance.scheme) }
        .sheet(isPresented: Binding(get: { app.showKeySheet && app.activeTool == nil && app.editor == nil }, set: { app.showKeySheet = $0 })) { KeyEntrySheet() }
        .environment(app)
        .preferredColorScheme(settings.appearance.scheme)
        .onAppear { Check.start(app) }
        .onChange(of: arrivals.action, initial: true) { if let a = arrivals.action { arrivals.action = nil; arrive(a) } }
        .photosPicker(isPresented: $picking, selection: $picked, matching: .images)
        .onChange(of: picked) { if let p = picked { picked = nil; Task { edit(await MediaIO.loadImage(p, maxPixelSize: 4096), "Photo") } } }
        .onOpenURL { open($0) }
        .alert("PixelCraft", isPresented: Binding(get: { wrong != nil }, set: { if !$0 { wrong = nil } })) { Button("OK", role: .cancel) {} } message: { Text(wrong ?? "") }
    }

    /// Whatever is open goes away first. An open design saves itself when it closes.
    private func clear(_ then: @escaping () -> Void) {
        let busy = app.activeTool != nil || app.editor != nil
        app.activeTool = nil; app.editor = nil; app.showKeySheet = false
        Task { if busy { try? await Task.sleep(for: .milliseconds(700)) }; then() }
    }
    private func arrive(_ a: Arrivals.Action) { clear { switch a { case .edit: picking = true; case .cutout: app.open(.removeBackground); case .camera: app.open(.camera); case .batch: app.open(.batch) } } }
    private func edit(_ i: CGImage?, _ name: String) { if let i { app.openEditor(AppModel.project(with: i, name: name)) } else { wrong = "This picture could not be opened." } }
    /// A picture shared from Files, Mail or another app.
    private func open(_ url: URL) {
        clear {
            Task {
                let i = await backgroundValue { () -> CGImage? in
                    let ours = url.startAccessingSecurityScopedResource()
                    defer { if ours { url.stopAccessingSecurityScopedResource() } }
                    return ImageKit.load(url: url, maxPixelSize: 4096)
                }
                edit(i, url.deletingPathExtension().lastPathComponent)
            }
        }
    }

    /// The key sheet belongs to whatever is on top.
    private func keys(_ tool: Bool) -> Binding<Bool> { Binding(get: { app.showKeySheet && (tool ? app.activeTool != nil : app.editor != nil) }, set: { app.showKeySheet = $0 }) }
}
