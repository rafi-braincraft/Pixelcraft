import CoreGraphics
import Foundation
import Observation
import UIKit

nonisolated enum Dirs {
    static let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    static func folder(_ name: String) -> URL {
        let url = documents.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    static var assets: URL { folder("Assets") }
    static var projects: URL { folder("Projects") }
    static var templates: URL { folder("Templates") }
    static var media: URL { folder("Media") }
}

/// Images used by projects, stored once and referenced by id ("<uuid>.png" or "<uuid>.jpg").
nonisolated enum AssetStore {
    nonisolated(unsafe) private static let cache: NSCache<NSString, CGImage> = {
        let c = NSCache<NSString, CGImage>()
        c.totalCostLimit = 400 * 1024 * 1024
        return c
    }()

    /// Pictures of the templates. They are drawn, not stored, and have a small cache of their own so that they never push out photos.
    nonisolated(unsafe) private static let drawn: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.totalCostLimit = 60 * 1024 * 1024; return c }()

    static func url(_ id: String) -> URL { Dirs.assets.appendingPathComponent(id) }

    /// Saves an image; photos without transparency are stored as high-quality JPEG.
    @discardableResult
    static func save(_ image: CGImage) throws -> String {
        let alpha = ImageKit.hasAlpha(image) && ImageKit.isCutout(image)
        let id = UUID().uuidString + (alpha ? ".png" : ".jpg")
        guard let data = alpha ? ImageKit.pngData(image) : ImageKit.jpegData(image, quality: 0.95) else {
            throw AppError("Could not save the image.")
        }
        try data.write(to: url(id), options: .atomic)
        cache.setObject(image, forKey: id as NSString, cost: image.bytesPerRow * image.height)
        return id
    }

    static func load(_ id: String) -> CGImage? {
        if TemplateArt.isArt(id) {
            if let c = drawn.object(forKey: id as NSString) { return c }
            guard let img = TemplateArt.picture(id) else { return nil }
            drawn.setObject(img, forKey: id as NSString, cost: img.bytesPerRow * img.height)
            return img
        }
        if let c = cache.object(forKey: id as NSString) { return c }
        guard let data = try? Data(contentsOf: url(id)), let img = ImageKit.load(data, maxPixelSize: 8192) else { return nil }
        cache.setObject(img, forKey: id as NSString, cost: img.bytesPerRow * img.height)
        return img
    }

    static func delete(_ id: String) {
        try? FileManager.default.removeItem(at: url(id))
        cache.removeObject(forKey: id as NSString)
    }

    static func allIDs() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: Dirs.assets.path)) ?? []
    }

    static func clearMemory() { cache.removeAllObjects(); drawn.removeAllObjects() }
}

// MARK: - Projects

@Observable
final class ProjectStore {
    static let shared = ProjectStore()

    private(set) var projects: [Project] = []
    private(set) var folders: [Folder] = []
    private(set) var templates: [Project] = []
    private var thumbs: [UUID: UIImage] = [:]
    /// Bumped when thumbnails change, so grids redraw.
    private(set) var revision = 0

    static let trashDays = 10.0
    /// Writes happen one after another, so an older save never lands on top of a newer one.
    private static let disk = DispatchQueue(label: "projects", qos: .utility)

    private init() {
        load()
        purgeTrash()
    }

    var activeProjects: [Project] {
        projects.filter { $0.deletedAt == nil }.sorted { $0.modified > $1.modified }
    }
    var trashedProjects: [Project] {
        projects.filter { $0.deletedAt != nil }.sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
    }

    func projects(in folder: UUID?) -> [Project] { activeProjects.filter { $0.folderID == folder } }

    private func load() {
        let dec = JSONDecoder()
        projects = Self.readAll(Dirs.projects, dec)
        templates = Self.readAll(Dirs.templates, dec)
        if let data = try? Data(contentsOf: Dirs.projects.appendingPathComponent("folders.json")),
           let f = try? dec.decode([Folder].self, from: data) { folders = f }
    }

    private static func readAll(_ dir: URL, _ dec: JSONDecoder) -> [Project] {
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" && $0.lastPathComponent != "folders.json" }
            .compactMap { try? dec.decode(Project.self, from: Data(contentsOf: $0)) }
    }

    private func saveFolders() {
        if let data = try? JSONEncoder().encode(folders) {
            try? data.write(to: Dirs.projects.appendingPathComponent("folders.json"), options: .atomic)
        }
    }

    private func dir(for p: Project) -> URL { p.isTemplate ? Dirs.templates : Dirs.projects }

    /// Saves a project (or template) and its thumbnail.
    func save(_ project: Project, thumbnail: CGImage? = nil) {
        var p = project
        p.modified = Date()
        let dir = dir(for: p)
        if p.isTemplate {
            if let i = templates.firstIndex(where: { $0.id == p.id }) { templates[i] = p } else { templates.insert(p, at: 0) }
        } else {
            if let i = projects.firstIndex(where: { $0.id == p.id }) { projects[i] = p } else { projects.append(p) }
        }
        let id = p.id
        Self.disk.async {
            if let data = try? JSONEncoder().encode(p) {
                try? data.write(to: dir.appendingPathComponent("\(id).json"), options: .atomic)
            }
            if let thumbnail, let jpg = ImageKit.jpegData(ImageKit.thumbnail(thumbnail, maxSide: 600), quality: 0.85) {
                try? jpg.write(to: dir.appendingPathComponent("\(id).jpg"), options: .atomic)
            }
        }
        if let thumbnail {
            thumbs[id] = UIImage(cgImage: ImageKit.thumbnail(thumbnail, maxSide: 600))
            revision += 1
        }
    }

    func thumbnail(_ p: Project) -> UIImage? {
        if let t = thumbs[p.id] { return t }
        let url = dir(for: p).appendingPathComponent("\(p.id).jpg")
        guard let img = UIImage(contentsOfFile: url.path) else { return nil }
        thumbs[p.id] = img
        return img
    }

    func project(_ id: UUID) -> Project? { projects.first { $0.id == id } ?? templates.first { $0.id == id } }

    func rename(_ id: UUID, to name: String) {
        guard var p = project(id) else { return }
        p.name = name
        save(p)
    }

    func duplicate(_ id: UUID) -> Project? {
        guard var p = project(id) else { return nil }
        p.id = UUID()
        p.name += " copy"
        p.created = Date()
        p.isTemplate = false
        p.deletedAt = nil
        save(p, thumbnail: nil)
        let src = dir(for: project(id)!).appendingPathComponent("\(id).jpg")
        try? FileManager.default.copyItem(at: src, to: Dirs.projects.appendingPathComponent("\(p.id).jpg"))
        revision += 1
        return p
    }

    func moveToTrash(_ ids: [UUID]) {
        for id in ids { if var p = project(id), !p.isTemplate { p.deletedAt = Date(); save(p) } }
    }

    func restore(_ id: UUID) {
        guard var p = project(id) else { return }
        p.deletedAt = nil
        save(p)
    }

    func deletePermanently(_ ids: [UUID]) {
        for id in ids {
            guard let p = project(id) else { continue }
            let dir = dir(for: p)
            // After any save that still waits, or that would bring the files back.
            Self.disk.async { for kind in ["json", "jpg"] { try? FileManager.default.removeItem(at: dir.appendingPathComponent("\(id).\(kind)")) } }
            projects.removeAll { $0.id == id }
            templates.removeAll { $0.id == id }
            thumbs[id] = nil
        }
        collectGarbage()
    }

    func emptyTrash() { deletePermanently(trashedProjects.map(\.id)) }

    private func purgeTrash() {
        let cutoff = Date().addingTimeInterval(-Self.trashDays * 86400)
        let old = projects.filter { ($0.deletedAt ?? .distantFuture) < cutoff }.map(\.id)
        if !old.isEmpty { deletePermanently(old) }
    }

    func move(_ ids: [UUID], to folder: UUID?) {
        for id in ids { if var p = project(id) { p.folderID = folder; save(p) } }
    }

    @discardableResult
    func createFolder(_ name: String) -> Folder {
        let f = Folder(name: name.isEmpty ? "New Folder" : name)
        folders.append(f)
        saveFolders()
        return f
    }

    func deleteFolder(_ id: UUID) {
        move(projects(in: id).map(\.id), to: nil)
        folders.removeAll { $0.id == id }
        saveFolders()
    }

    func renameFolder(_ id: UUID, to name: String) {
        guard let i = folders.firstIndex(where: { $0.id == id }) else { return }
        folders[i].name = name
        saveFolders()
    }

    /// Saves a copy of `project` as a reusable template.
    func saveAsTemplate(_ project: Project, thumbnail: CGImage?) {
        var t = project
        t.id = UUID()
        t.isTemplate = true
        t.folderID = nil
        t.deletedAt = nil
        t.templateCategory = "My Templates"
        save(t, thumbnail: thumbnail)
    }

    /// Deletes assets no project, template, brand kit or built-in template still uses.
    func collectGarbage() {
        var used = Set<String>()
        for p in projects + templates { used.formUnion(p.assetIDs) }
        used.formUnion(BrandKit.shared.logos)
        used.formUnion(TemplateLibrary.placeholderIDs)
        let keep = used
        Task.detached(priority: .utility) {
            for id in AssetStore.allIDs() where !keep.contains(id) { AssetStore.delete(id) }
        }
    }

    /// Bytes used by projects, assets and media.
    func storageUsed() -> Int64 {
        var total: Int64 = 0
        for dir in [Dirs.assets, Dirs.projects, Dirs.templates, Dirs.media] {
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey])) ?? []
            for f in files { total += Int64((try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        }
        return total
    }

    /// Clears caches and temporary files; keeps all projects.
    func freeUpSpace() {
        AssetStore.clearMemory()
        TemplatePictures.clear()
        thumbs.removeAll()
        let tmp = FileManager.default.temporaryDirectory
        for f in (try? FileManager.default.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil)) ?? [] {
            try? FileManager.default.removeItem(at: f)
        }
        URLCache.shared.removeAllCachedResponses()
        collectGarbage()
        revision += 1
    }
}

// MARK: - Media library (generated images and videos)

nonisolated struct MediaItem: Codable, Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable { case image, video, gif }
    var id = UUID()
    var kind: Kind
    var file: String
    var tool: String
    var prompt: String?
    var date = Date()
    var favourite: Bool?
    var url: URL { Dirs.media.appendingPathComponent(file) }
    /// Pictures are filed as PNG when they are see-through.
    var isCutout: Bool { kind == .image && file.hasSuffix(".png") }
}

@Observable
final class MediaStore {
    static let shared = MediaStore()
    private(set) var items: [MediaItem] = []
    private var indexURL: URL { Dirs.media.appendingPathComponent("index.json") }

    private init() {
        if let data = try? Data(contentsOf: indexURL), let list = try? JSONDecoder().decode([MediaItem].self, from: data) {
            items = list.filter { FileManager.default.fileExists(atPath: $0.url.path) }
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) { try? data.write(to: indexURL, options: .atomic) }
    }

    /// Files a picture. It is written away from the interface, which can take a second for large ones.
    @discardableResult
    func keep(_ image: CGImage, tool: String, prompt: String? = nil) async -> MediaItem? {
        let folder = Dirs.media
        let made = await backgroundValue { () -> String? in
            let png = ImageKit.hasAlpha(image) && ImageKit.isCutout(image), file = UUID().uuidString + (png ? ".png" : ".jpg")
            guard let data = png ? ImageKit.pngData(image) : ImageKit.jpegData(image, quality: 0.95), (try? data.write(to: folder.appendingPathComponent(file))) != nil else { return nil }
            return file
        }
        guard let file = made else { return nil }
        let item = MediaItem(kind: .image, file: file, tool: tool, prompt: prompt)
        items.insert(item, at: 0)
        persist()
        return item
    }

    @discardableResult
    func addFile(_ url: URL, kind: MediaItem.Kind, tool: String, prompt: String? = nil) -> MediaItem? {
        let file = UUID().uuidString + "." + (url.pathExtension.isEmpty ? "mp4" : url.pathExtension)
        let dst = Dirs.media.appendingPathComponent(file)
        guard (try? FileManager.default.copyItem(at: url, to: dst)) != nil else { return nil }
        let item = MediaItem(kind: kind, file: file, tool: tool, prompt: prompt)
        items.insert(item, at: 0)
        persist()
        return item
    }

    func toggleFavourite(_ item: MediaItem) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[i].favourite = items[i].favourite == true ? nil : true
        persist()
    }

    func delete(_ item: MediaItem) {
        try? FileManager.default.removeItem(at: item.url)
        items.removeAll { $0.id == item.id }
        persist()
    }
}

// MARK: - Brand kit

@Observable
final class BrandKit {
    static let shared = BrandKit()
    private struct Stored: Codable { var colors: [RGBA]; var fonts: [String]; var logos: [String] }

    var colors: [RGBA] = [] { didSet { persist() } }
    var fonts: [String] = [] { didSet { persist() } }
    var logos: [String] = [] { didSet { persist() } }
    private var url: URL { Dirs.documents.appendingPathComponent("brandkit.json") }

    private init() {
        if let data = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(Stored.self, from: data) {
            colors = s.colors
            fonts = s.fonts
            logos = s.logos
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(Stored(colors: colors, fonts: fonts, logos: logos)) {
            try? data.write(to: url, options: .atomic)
        }
    }

    func addLogo(_ image: CGImage) {
        if let id = try? AssetStore.save(ImageKit.trimmed(image)) { logos.append(id) }
    }
}
