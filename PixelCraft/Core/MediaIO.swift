import AVFoundation
import CoreTransferable
import Photos
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// A video picked from Photos, copied into the app's temporary folder.
nonisolated struct PickedMovie: Transferable, Sendable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("picked", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let dst = dir.appendingPathComponent(UUID().uuidString + "." + ext)
            try FileManager.default.copyItem(at: received.file, to: dst)
            return PickedMovie(url: dst)
        }
    }
}

/// A PNG (or JPEG) for ShareLink.
nonisolated struct ShareableImage: Transferable, Sendable {
    let data: Data
    let name: String
    let isPNG: Bool

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.data }
            .suggestedFileName { $0.name + ".png" }
            .exportingCondition { $0.isPNG }
        DataRepresentation(exportedContentType: .jpeg) { $0.data }
            .suggestedFileName { $0.name + ".jpg" }
            .exportingCondition { !$0.isPNG }
    }

    init?(_ image: CGImage, name: String = "PixelCraft", png: Bool = true) {
        guard let data = png ? ImageKit.pngData(image) : ImageKit.jpegData(image) else { return nil }
        self.data = data
        self.name = name
        self.isPNG = png
    }
}

enum MediaIO {
    /// Loads a picked photo as a CGImage (orientation applied).
    static func loadImage(_ item: PhotosPickerItem, maxPixelSize: Int = 2400) async -> CGImage? {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return await backgroundValue { ImageKit.load(data, maxPixelSize: maxPixelSize) }
    }

    static func loadImages(_ items: [PhotosPickerItem], maxPixelSize: Int = 2400) async -> [CGImage] {
        var out: [CGImage] = []
        for item in items {
            if let img = await loadImage(item, maxPixelSize: maxPixelSize) { out.append(img) }
        }
        return out
    }

    static func loadMovie(_ item: PhotosPickerItem) async -> URL? {
        (try? await item.loadTransferable(type: PickedMovie.self))?.url
    }

    private static func authorizeAdd() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        return status == .authorized || status == .limited
    }

    static func saveImage(_ image: CGImage, png: Bool = true) async throws {
        guard await authorizeAdd() else { throw AppError("Allow PixelCraft to add photos in Settings ▸ Privacy ▸ Photos.") }
        guard let data = png ? ImageKit.pngData(image) : ImageKit.jpegData(image) else { throw AppError("Could not encode the image.") }
        try await PHPhotoLibrary.shared().performChanges {
            let req = PHAssetCreationRequest.forAsset()
            req.addResource(with: .photo, data: data, options: nil)
        }
    }

    static func saveImageData(_ data: Data) async throws {
        guard await authorizeAdd() else { throw AppError("Allow PixelCraft to add photos in Settings ▸ Privacy ▸ Photos.") }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
        }
    }

    static func saveVideo(_ url: URL) async throws {
        guard await authorizeAdd() else { throw AppError("Allow PixelCraft to add photos in Settings ▸ Privacy ▸ Photos.") }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: url, options: nil)
        }
    }
}

enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func snap() { UISelectionFeedbackGenerator().selectionChanged() }
}

/// Presents the system share sheet for arbitrary items (used for multi-image export).
struct ActivitySheet: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

/// Writes images to temporary files with the given names, for sharing several at once.
nonisolated enum TempFiles {
    static func write(_ images: [CGImage], names: [String], png: Bool) -> [URL] {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("export-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var urls: [URL] = []
        for (i, img) in images.enumerated() {
            let name = i < names.count ? names[i] : "image-\(i + 1)"
            let url = dir.appendingPathComponent(name + (png ? ".png" : ".jpg"))
            if let data = png ? ImageKit.pngData(img) : ImageKit.jpegData(img), (try? data.write(to: url)) != nil {
                urls.append(url)
            }
        }
        return urls
    }

    static func newURL(_ ext: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + ext)
    }
}
