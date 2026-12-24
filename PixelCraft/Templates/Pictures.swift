import Foundation
import UIKit

/// The pictures of the templates in lists. Made in the background when a list shows them, then kept in the caches folder.
nonisolated enum TemplatePictures {
    nonisolated(unsafe) private static let memory: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.totalCostLimit = 80 * 1024 * 1024; return c }()
    private static let base = URL.cachesDirectory.appending(path: "TemplatePictures", directoryHint: .isDirectory)
    /// One folder for every build, so that an update never shows old pictures.
    private static let folder: URL = {
        let made = Bundle.main.executableURL.flatMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate } ?? .distantPast
        let mine = base.appending(path: "\(Int(made.timeIntervalSince1970))", directoryHint: .isDirectory)
        for old in (try? FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)) ?? [] where old.lastPathComponent != mine.lastPathComponent { try? FileManager.default.removeItem(at: old) }
        return mine
    }()
    private static func file(_ d: Design) -> URL { folder.appending(path: d.id.replacingOccurrences(of: "/", with: "-") + ".jpg") }

    /// Drawing one takes a moment, so only a few are drawn at the same time.
    private actor Maker {
        func make(_ d: Design) async -> UIImage? {
            // Scrolled past while it was waiting.
            guard !Task.isCancelled else { return nil }
            var p = d.project()
            // The soft shadow takes a model and much longer. At this size a plain one looks the same.
            for i in p.layers.indices where p.layers[i].shadow.mode == .soft3D { p.layers[i].shadow = ShadowStyle(mode: .drop, opacity: 0.32, blur: 0.05, offsetX: 0, offsetY: 0.03) }
            let page = p.width / Double(p.pages)
            guard let all = await CanvasRenderer.render(p, scale: 460 / page), let first = p.pages == 1 ? all : all.cropping(to: CGRect(x: 0, y: 0, width: all.width / p.pages, height: all.height)) else { return nil }
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if let j = ImageKit.jpegData(first, quality: 0.84) { try? j.write(to: file(d), options: .atomic) }
            return keep(first, d)
        }
    }
    private static let makers = [Maker(), Maker(), Maker()]

    private static func keep(_ i: CGImage, _ d: Design) -> UIImage {
        let u = UIImage(cgImage: i)
        memory.setObject(u, forKey: d.id as NSString, cost: i.bytesPerRow * i.height)
        return u
    }

    /// What is in memory already, to show it without a flicker.
    static func ready(_ d: Design) -> UIImage? { memory.object(forKey: d.id as NSString) }

    /// The first page of a template, 460 pixels wide.
    static func picture(_ d: Design) async -> UIImage? {
        if let i = ready(d) { return i }
        if let i = await backgroundValue({ ImageKit.load(url: file(d), maxPixelSize: 1200) }) { return keep(i, d) }
        return await makers[abs(d.id.hashValue % makers.count)].make(d)
    }

    static func clear() { memory.removeAllObjects(); try? FileManager.default.removeItem(at: folder) }
}
