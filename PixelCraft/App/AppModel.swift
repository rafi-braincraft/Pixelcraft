import CoreGraphics
import Observation
import SwiftUI

/// An open editor: the project plus an optional panel to show first.
struct EditorSession: Identifiable {
    let id = UUID()
    var project: Project
    var initialPanel: EditorPanel?
    /// Layer to select on open.
    var selectLayer: UUID?
}

@Observable
final class AppModel {
    enum Tab: Hashable { case home, projects, batch, media, settings }

    var tab: Tab = .home
    var activeTool: ToolID?
    var editor: EditorSession?
    private var pendingEditor: EditorSession?
    var showKeySheet = false
    /// The template screen, while it is open.
    var browse: TemplateBrowse?

    func open(_ tool: ToolID) {
        AppSettings.shared.noteToolUsed(tool.rawValue)
        if tool == .batch {
            activeTool = nil
            tab = .batch
        } else if let direct = tool.editorStart {
            openEditor(direct())
        } else {
            activeTool = tool
        }
    }

    func openEditor(_ session: EditorSession) {
        if activeTool != nil {
            pendingEditor = session
            activeTool = nil
        } else {
            editor = session
        }
    }

    func openEditor(_ project: Project, panel: EditorPanel? = nil) {
        openEditor(EditorSession(project: project, initialPanel: panel))
    }

    /// Called when a tool's full-screen cover finishes dismissing.
    func toolDismissed() {
        if let p = pendingEditor {
            pendingEditor = nil
            // Let the dismissal finish before presenting the next cover.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 350_000_000)
                self.editor = p
            }
        }
    }

    /// A project whose canvas is the image itself.
    static func project(with image: CGImage, name: String = "Untitled", panel: EditorPanel? = nil) -> EditorSession {
        let img = ImageKit.downscaled(image, maxSide: 4096)
        let id = (try? AssetStore.save(img)) ?? ""
        let size = CGSize(width: img.width, height: img.height)
        let cutout = ImageKit.isCutout(img)
        var p = Project(name: name, width: size.width, height: size.height, background: cutout ? .transparent : .color(.white))
        var layer = Layer(name: cutout ? (OnDeviceAI.label(for: img) ?? "Object") : "Photo", content: .image(id),
                          center: CGPoint(x: size.width / 2, y: size.height / 2), size: size)
        if cutout { layer.name = OnDeviceAI.label(for: ImageKit.flattened(img, on: CGColor(gray: 1, alpha: 1))) ?? "Object" }
        p.layers = [layer]
        return EditorSession(project: p, initialPanel: panel, selectLayer: layer.id)
    }

    /// A blank canvas of the given size, optionally with an image placed in it.
    static func project(canvas: CGSize, image: CGImage? = nil, background: Fill = .color(.white), name: String = "Untitled",
                        fit: Double = 0.8) -> EditorSession
    {
        var p = Project(name: name, width: canvas.width, height: canvas.height, background: background)
        var select: UUID?
        if let image, let id = try? AssetStore.save(ImageKit.downscaled(image, maxSide: 4096)) {
            var l = Layer.image(id, imageSize: ImageKit.size(image), in: canvas, fraction: fit)
            if ImageKit.isCutout(image) { l.name = OnDeviceAI.label(for: ImageKit.flattened(image, on: CGColor(gray: 1, alpha: 1))) ?? "Object" }
            p.layers.append(l)
            select = l.id
        }
        return EditorSession(project: p, selectLayer: select)
    }
}
