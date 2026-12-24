import SwiftUI

/// Saves or shares the finished design as pictures, slides or a video.
struct ExportSheet: View {
    let model: EditorModel
    @Environment(\.dismiss) private var dismiss
    @State private var settings = AppSettings.shared
    @State private var asVideo = false
    @State private var name = ""
    @State private var preview: CGImage?
    @State private var progress: Double?
    @State private var working = false
    @State private var saved = false
    @State private var error: String?
    @State private var sharing: Shared?
    private struct Shared: Identifiable { let id = UUID(); var items: [Any] }

    private var project: Project { model.project }
    private var scale: Double { min(settings.exportScale, CanvasPreset.maxSide / max(project.width, project.height)) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ZStack {
                        if let preview { ImagePreview(image: preview) } else { ProgressView() }
                    }.frame(height: 220).frame(maxWidth: .infinity).listRowBackground(Color.clear)
                }
                if project.isAnimated {
                    Picker("Export as", selection: $asVideo) { Text("Picture").tag(false); Text("Video").tag(true) }.pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
                Section {
                    if asVideo {
                        Picker("Length", selection: Binding(get: { project.animationLength }, set: { v in model.change { $0.animationLength = v } })) { ForEach([6.0, 10, 15], id: \.self) { Text("\(Int($0)) seconds").tag($0) } }
                        MovieFormatPicker()
                    } else {
                        Picker("Format", selection: $settings.exportFormat) { Text("PNG, keeps transparency").tag(AppSettings.ExportFormat.png); Text("JPG, smaller file").tag(AppSettings.ExportFormat.jpg) }
                        Picker("Size", selection: $settings.exportScale) { ForEach([1.0, 2, 3], id: \.self) { s in Text("\(Int(s))×").tag(s) } }
                    }
                    TextField("File name", text: $name)
                } footer: { Text(summary) }
                Section {
                    Button { run(share: false) } label: { row(saved ? "Saved to Photos" : "Save to Photos", saved ? "checkmark" : "arrow.down.to.line") }
                    Button { run(share: true) } label: { row("Share or save to Files", "square.and.arrow.up") }
                }.disabled(working)
                if let progress { ProgressView(value: progress) { Text("Making the video").font(.footnote) } } else if working { HStack { ProgressView(); Text("Drawing at full size").font(.footnote) } }
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            }
            .navigationTitle("Export").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $sharing) { ActivitySheet(items: $0.items).presentationDetents([.medium, .large]) }
        }
        .task {
            asVideo = project.isAnimated
            let prefix = settings.filenamePrefix
            name = project.name == "Untitled" ? (prefix.isEmpty ? "PixelCraft" : prefix) : project.name
            preview = await CanvasRenderer.thumbnail(project, maxSide: 900)
        }
        .onChange(of: settings.exportScale) { saved = false }
        .onChange(of: settings.exportFormat) { saved = false }
        .onChange(of: asVideo) { saved = false }
    }

    private var summary: String {
        let slides = project.pages, w = Int((project.width / Double(slides) * scale).rounded()), h = Int((project.height * scale).rounded())
        if asVideo { let s = min(1920 / max(project.width, project.height), 8); return "\(Int(project.width * s)) × \(Int(project.height * s)) pixels, 30 frames a second" }
        let size = "\(w) × \(h) pixels" + (scale < settings.exportScale ? ", the largest size possible" : "")
        return slides > 1 ? "\(slides) slides of \(size)" : size
    }
    private func row(_ title: String, _ symbol: String) -> some View { Label(title, systemImage: symbol).frame(maxWidth: .infinity, alignment: .leading) }

    private func run(share: Bool) {
        working = true
        error = nil
        let project = project, png = settings.exportFormat == .png, scale = scale, name = name.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/", with: "-")
        Task {
            defer { working = false; progress = nil }
            do {
                if asVideo {
                    progress = 0
                    let url = try await CanvasRenderer.exportVideo(project) { p in Task { @MainActor in if working { progress = p } } }
                    if share {
                        let named = url.deletingLastPathComponent().appendingPathComponent((name.isEmpty ? "PixelCraft" : name) + ".mp4")
                        try? FileManager.default.removeItem(at: named)
                        try FileManager.default.moveItem(at: url, to: named)
                        sharing = Shared(items: [named])
                    } else { try await MediaIO.saveVideo(url); done() }
                    return
                }
                guard let full = await CanvasRenderer.render(project, scale: scale) else { throw AppError("The design could not be drawn at this size. Try a smaller one.") }
                let pages = await backgroundValue { CanvasRenderer.pages(png ? full : ImageKit.flattened(full, on: CGColor(gray: 1, alpha: 1)), count: project.pages) }
                if share {
                    let names = pages.indices.map { pages.count == 1 ? name : "\(name) \($0 + 1)" }
                    let urls = await backgroundValue { TempFiles.write(pages, names: names, png: png) }
                    guard !urls.isEmpty else { throw AppError("The file could not be written. Free some space and try again.") }
                    sharing = Shared(items: urls)
                } else {
                    for p in pages { try await MediaIO.saveImage(p, png: png) }
                    done()
                }
            } catch { self.error = error.localizedDescription }
        }
    }
    private func done() { saved = true; Haptics.success() }
}

/// The kind of file videos are saved as.
struct MovieFormatPicker: View {
    @State private var settings = AppSettings.shared
    var body: some View {
        Picker("Video format", selection: $settings.movieFormat) { Text("HEVC, best picture").tag(AppSettings.MovieChoice.hevc); Text("H.264, plays everywhere").tag(AppSettings.MovieChoice.h264) }
    }
}
