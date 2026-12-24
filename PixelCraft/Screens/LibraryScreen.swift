import SwiftUI

/// Every picture, video and GIF the tools made.
struct LibraryScreen: View {
    @Environment(AppModel.self) private var app
    @State private var media = MediaStore.shared
    @State private var kind: String?
    @State private var open: MediaItem?
    private static func fits(_ i: MediaItem, _ kind: String?) -> Bool { switch kind { case "Favourites": i.favourite == true; case "Pictures": i.kind == .image && !i.isCutout; case "Cutouts": i.isCutout; case "Videos": i.kind == .video; case "GIFs": i.kind == .gif; default: true } }
    private var items: [MediaItem] { media.items.filter { Self.fits($0, kind) } }
    /// Only kinds that hold something.
    private var kinds: [String] { ["Favourites", "Pictures", "Cutouts", "Videos", "GIFs"].filter { k in k == kind || media.items.contains { Self.fits($0, k) } } }

    var body: some View {
        NavigationStack {
            ScrollView {
                if !media.items.isEmpty { ChipRow(items: kinds, title: { $0 }, selection: $kind).padding(.vertical, 8) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 6)], spacing: 6) {
                    ForEach(items) { m in
                        Button { open = m } label: { MediaThumb(item: m) }.buttonStyle(.plain)
                            .contextMenu { Button { media.toggleFavourite(m) } label: { Label(m.favourite == true ? "Not a favourite" : "Favourite", systemImage: m.favourite == true ? "heart.slash" : "heart") }; if m.kind == .image { Button { edit(m) } label: { Label("Edit", systemImage: "slider.horizontal.3") } }; ShareLink(item: m.url); Button(role: .destructive) { media.delete(m) } label: { Label("Delete", systemImage: "trash") } }
                    }
                }.padding(.horizontal)
            }
            .overlay { if items.isEmpty { ContentUnavailableView("Nothing here yet", systemImage: "photo.stack", description: Text("Results from the tools are kept here, so you can use them again.")) } }
            .navigationTitle("Library")
            .sheet(item: $open) { m in MediaDetail(item: m) { edit(m) } }
        }
    }
    private func edit(_ m: MediaItem) {
        open = nil
        Task { if let i = await backgroundValue({ ImageKit.load(url: m.url, maxPixelSize: 4096) }) { app.openEditor(AppModel.project(with: i, name: m.tool)) } }
    }
}

private struct MediaThumb: View {
    let item: MediaItem
    @State private var image: CGImage?
    var body: some View {
        Color(.secondarySystemBackground).aspectRatio(1, contentMode: .fit)
            .overlay { if item.kind == .video { if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() } } else { FileThumb(url: item.url) } }.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(alignment: .bottomTrailing) { if item.kind != .image { Image(systemName: item.kind == .video ? "video.fill" : "photo.stack.fill").font(.caption2).foregroundStyle(.white).shadow(radius: 2).padding(6) } }
            .overlay(alignment: .topTrailing) { if item.favourite == true { Image(systemName: "heart.fill").font(.caption2).foregroundStyle(.white).shadow(radius: 2).padding(6).accessibilityLabel("Favourite") } }
            .contentShape(Rectangle()).accessibilityLabel(item.tool)
            .task { if item.kind == .video { image = await VideoKit.poster(item.url, side: 300) } }
    }
}

private struct MediaDetail: View {
    let item: MediaItem
    let edit: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var image: CGImage?
    @State private var player = LoopPlayer()
    @State private var saved = false
    @State private var liked = false
    @State private var error: String?
    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                switch item.kind {
                case .image: if let image { ImagePreview(image: image) } else { ProgressView().frame(maxHeight: .infinity) }
                case .video: LoopView(player: player)
                case .gif: GIFView(url: item.url)
                }
                if let p = item.prompt, !p.isEmpty { Text(p).font(.footnote).foregroundStyle(.secondary).lineLimit(3).textSelection(.enabled) }
                HStack(spacing: 10) {
                    Button { save() } label: { Label(saved ? "Saved" : "Save", systemImage: saved ? "checkmark" : "arrow.down.to.line").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                    ShareLink(item: item.url) { Label("Share", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                    if item.kind == .image { Button(action: edit) { Label("Edit", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent) }
                }.controlSize(.large)
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            }
            .padding().navigationTitle(item.tool).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button(role: .destructive) { MediaStore.shared.delete(item); dismiss() } label: { Image(systemName: "trash") }.accessibilityLabel("Delete") }; ToolbarItem(placement: .topBarTrailing) { Button { MediaStore.shared.toggleFavourite(item); liked.toggle(); Haptics.tap() } label: { Image(systemName: liked ? "heart.fill" : "heart") }.accessibilityLabel(liked ? "Not a favourite" : "Favourite") }; ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .task {
            let u = item.url
            liked = item.favourite == true
            if item.kind == .image { image = await backgroundValue { ImageKit.load(url: u, maxPixelSize: 2400) } } else if item.kind == .video, let d = try? await VideoKit.info(u).duration { player.load(u, from: 0, to: d); player.play() }
        }
        .onDisappear { player.stop() }
    }
    private func save() {
        Task {
            do { switch item.kind { case .video: try await MediaIO.saveVideo(item.url); default: try await MediaIO.saveImageData(Data(contentsOf: item.url)) }; saved = true; Haptics.success() } catch { self.error = error.localizedDescription }
        }
    }
}
