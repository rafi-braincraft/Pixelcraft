import CoreML
import SwiftUI

/// Debug builds can walk through the app by themselves and keep a picture of every stop in Documents/check, so all screens can be looked at on
/// the simulator and on a phone: `-tour "tab:batch,tool:retouch,panel:shadow,template:Summer Sale" -wait 3 -photos a.jpg,b.jpg -video a.mp4`.
/// Release builds ignore all of it.
enum Check {
    #if DEBUG
    private static func value(_ key: String) -> String? { UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)[key] as? String }
    /// Paths on the Mac, or inside Documents.
    private static func file(_ s: Substring) -> URL { s.hasPrefix("/") ? URL(fileURLWithPath: String(s)) : URL.documentsDirectory.appending(path: String(s)) }
    static let photos: [CGImage] = value("photos") == "sample" ? [Sample.picture()].compactMap(\.self) : (value("photos") ?? "").split(separator: ",").compactMap { ImageKit.load(url: file($0), maxPixelSize: 2400) }
    private static var given = false
    /// The first picture, once for every stop.
    static func photo() -> CGImage? { defer { given = true }; return given ? nil : photos.first }
    /// A copy, as Photos would hand over.
    static let video: URL? = value("video").flatMap { p in let to = TempFiles.newURL("mp4"); return (try? FileManager.default.copyItem(at: file(p[...]), to: to)).map { to } }

    static func start(_ app: AppModel) {
        guard let tour = value("tour") else { return }
        let wait = value("wait").flatMap(Double.init) ?? 3, folder = URL.documentsDirectory.appending(path: "check")
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Memory twice a second, for the console: the system stops an app that takes too much, without a word.
        Task.detached {
            while !Task.isCancelled { print(String(format: "%.1f s  uses %d MB, %d MB left, %d editors", ProcessInfo.processInfo.systemUptime.truncatingRemainder(dividingBy: 1000), used(), os_proc_available_memory() / 1_048_576, made)); fflush(stdout); try? await Task.sleep(for: .seconds(0.5)) }
        }
        print("folder", URL.documentsDirectory.path)
        // What a tour opens is saved like any design. It goes again at the end, with the projects named in `-tidy id,id`.
        let mine = Set(ProjectStore.shared.projects.map(\.id)), old = (value("tidy") ?? "").split(separator: ",").compactMap { UUID(uuidString: String($0)) }
        Task {
            var opened = Set<UUID>()
            if value("pad") != nil { try? await Task.sleep(for: .seconds(0.5)); widen() }
            for stop in tour.split(separator: ",").map(String.init) {
                print("stop", stop); fflush(stdout)
                given = false
                if stop.hasPrefix("make:") { await make(String(stop.dropFirst(5)), folder); continue }
                open(stop, app)
                try? await Task.sleep(for: .seconds(wait))
                if let v = value("scroll").flatMap(Double.init) { await scroll(v) }
                picture()?.write(to: folder.appending(path: stop.replacingOccurrences(of: ":", with: "-") + ".jpg"))
                if let e = app.editor { opened.insert(e.project.id) }
                app.activeTool = nil; app.editor = nil; app.browse = nil
                try? await Task.sleep(for: .seconds(0.8))
            }
            ProjectStore.shared.deletePermanently(opened.subtracting(mine) + old)
            log("\(ProjectStore.shared.projects.count) projects left, \(mine.count) before")
            Data("done".utf8).write(to: folder.appending(path: "done"))
        }
    }

    /// `make:big|huge|restore|extend|erase|straight|batch` runs a photo tool to the end on every photo and writes what it makes.
    private static func still(_ what: String, _ folder: URL) async -> Bool {
        guard ["big", "huge", "restore", "extend", "erase", "straight", "batch"].contains(what) else { return false }
        for (n, i) in photos.enumerated() {
            let began = Date(), w = i.width, h = i.height
            do {
                let made: [CGImage]
                switch what {
                case "big", "huge": made = [await backgroundValue { OnDeviceAI.upscale(i, factor: what == "big" ? 2 : 4) }].compactMap(\.self)
                case "restore": made = [await backgroundValue { RepairSettings(noise: 0.4, sharpness: 0.5, light: 0.6, colour: 0.5, haze: 0).apply(i) }].compactMap(\.self)
                case "extend": made = [try await inBackground { let s = Int(Double(max(w, h)) * 1.33), r = CGRect(x: (s - w) / 2, y: (s - h) / 2, width: w, height: h); return try Extend.fill(i, s, s, r) }]
                case "erase": made = [try await inBackground {
                    // A spot a third of the way in.
                    guard let m = Painting.mask([Stroke2D(points: [CGPoint(x: 0.32, y: 0.42), CGPoint(x: 0.36, y: 0.52)], width: 0.12)], width: w, height: h, soft: Double(min(w, h)) * 0.0015) else { throw AppError("no mask") }
                    return try Inpaint.fill(i, mask: m)
                }]
                case "straight": made = [await backgroundValue { ImageKit.rotated(i, radians: 0.07, cropToFill: true).flatMap { OnDeviceAI.straighten($0) } }].compactMap(\.self)
                default:
                    let u = TempFiles.newURL("png"); try ImageKit.pngData(i)?.write(to: u, options: .atomic)
                    var plain = BatchPlan(), rich = BatchPlan(); plain.margin = 0.1
                    rich.back = .color(RGBA.palette[9]); rich.straighten = true; rich.auto = true; rich.upscale = true; rich.preset = "Story"
                    made = [try await plain.apply(u), try await rich.apply(u)]
                }
                if made.isEmpty { log("\(what) \(n): nothing made") }
                for (k, m) in made.enumerated() { (ImageKit.jpegData(m, quality: 0.92) ?? Data()).write(to: folder.appending(path: "\(what)-\(n)-\(k).jpg")) }
                log(String(format: "made %@ %d in %.2f s: %@ from %dx%d", what, n, Date().timeIntervalSince(began), made.map { "\($0.width)x\($0.height)" }.joined(separator: ", "), w, h))
            } catch { log("failed to make \(what) \(n): \(error.localizedDescription)") }
        }
        return true
    }

    /// `make:shadow|pin|circle|collage|templates|designs` puts many results of one function on one sheet, for every photo.
    private static func sheet(_ what: String, _ folder: URL) async -> Bool {
        guard ["shadow", "pin", "circle", "collage", "templates", "designs"].contains(what) else { return false }
        for (n, i) in photos.enumerated() where what != "collage" || n == 0 {
            let began = Date()
            do {
                var made: [CGImage] = []
                func add(_ p: Project) async { if let x = await CanvasRenderer.thumbnail(p, maxSide: 640) { made.append(x) } else { log("\(what) \(n): nothing drawn") } }
                switch what {
                case "shadow":
                    let s = try await inBackground { try ProductBuilder.subject(i) }
                    var styles = ["auto", "left", "overhead", "right"].map { p in var x = ProductBuilder.floorShadow; x.preset = p; return x }
                    for (x, y, size, lift) in [(0.0, 1.0, 0.15, 0.0), (0.7, -0.7, 0.15, 0), (-0.7, -0.7, 0.7, 0), (-1, 0.3, 0.15, 0.25)] {
                        var t = ProductBuilder.floorShadow; t.preset = nil; t.padX = x; t.padY = y; t.lightSize = size; t.lift = lift; styles.append(t)
                    }
                    for t in styles { await add(try ProductBuilder.project(s, name: "Check", canvas: CGSize(width: 1000, height: 1000), background: .color(.white), margin: 0.2, shadow: t, pin: false)) }
                case "pin":
                    let s = try await inBackground { try ProductBuilder.subject(i) }
                    for c in [CGSize(width: 1080, height: 1080), CGSize(width: 1080, height: 1920), CGSize(width: 1920, height: 1080)] { await add(try ProductBuilder.project(s, name: "Check", canvas: c, background: .color(RGBA.palette[9]))) }
                case "circle":
                    for (x, y, rx, ry) in [(0.5, 0.5, 0.3, 0.42), (0.36, 0.5, 0.2, 0.3), (0.7, 0.55, 0.16, 0.24)] {
                        let ring = (0..<40).map { k in let a = Double(k) / 40 * 2 * .pi; return CGPoint(x: x + rx * cos(a), y: y + ry * sin(a)) }
                        do {
                            made.append(contentsOf: try await inBackground { () -> [CGImage] in
                                let m = try Lasso.mask(ring, in: i), c = CIImage(cgImage: i), dark = c.applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: -2.5])
                                let out = c.applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: dark, kCIInputMaskImageKey: CIImage(cgImage: m)])
                                return [ImageKit.ciContext.createCGImage(out, from: c.extent, format: .RGBA8, colorSpace: ImageKit.sRGB).map { ImageKit.downscaled($0, maxSide: 640) }].compactMap(\.self)
                            })
                        } catch { log("circle \(n) at \(x), \(y): \(error.localizedDescription)") }
                    }
                case "collage":
                    for (k, cells) in CollageGrid.layouts(photos.count).enumerated() { await add(try CollageGrid.project(photos, cells: cells, canvas: CGSize(width: 1080, height: k % 2 == 0 ? 1080 : 1350), gap: 0.02, corner: k % 3 == 0 ? 0 : 0.08, background: .color(.white))) }
                case "designs":
                    // A photo of the user in every 40th design, each opened like in the app.
                    for d in stride(from: 0, to: Briefs.designs.count, by: 40).map({ Briefs.designs[$0] }) {
                        let m = EditorModel(EditorSession(project: d.project().fresh()))
                        for l in m.project.layers where l.replaceable { await m.replace(l.id, with: i); if m.offerCutout != nil { await m.cutOut(l.id) } }
                        await add(m.project)
                    }
                default:
                    for t in TemplateLibrary.shared {
                        let m = EditorModel(EditorSession(project: t.fresh()))
                        for l in m.project.layers where l.replaceable { await m.replace(l.id, with: i); if m.offerCutout != nil { await m.cutOut(l.id) } }
                        await add(m.project)
                    }
                }
                (tiled(made).flatMap { ImageKit.jpegData($0, quality: 0.9) } ?? Data()).write(to: folder.appending(path: "\(what)-\(n).jpg"))
                log(String(format: "made %@ %d: %d pictures in %.2f s", what, n, made.count, Date().timeIntervalSince(began)))
            } catch { log("failed to make \(what) \(n): \(error.localizedDescription)") }
        }
        return true
    }
    /// `make:gallery` draws the list pictures of all designs, to time them.
    private static func gallery(_ folder: URL) async {
        TemplatePictures.clear()
        let all = Briefs.designs, began = Date()
        let made = await withTaskGroup(of: Bool.self) { g in for d in all { g.addTask { await TemplatePictures.picture(d) != nil } }; return await g.reduce(0) { $0 + ($1 ? 1 : 0) } }
        log(String(format: "gallery: %d of %d in %.1f s", made, all.count, Date().timeIntervalSince(began)))
        let missing = Mood.allFonts.filter { UIFont(name: $0, size: 12) == nil }
        log("fonts missing: \(missing.sorted())")
        var some: [CGImage] = []
        for n in stride(from: 0, to: all.count, by: 25) { if let i = await TemplatePictures.picture(all[n])?.cgImage { some.append(i) } }
        (tiled(some).flatMap { ImageKit.jpegData($0, quality: 0.85) } ?? Data()).write(to: folder.appending(path: "gallery.jpg"))
    }
    /// Pictures side by side, four in a row.
    private static func tiled(_ all: [CGImage]) -> CGImage? {
        let across = min(all.count, 4), side = 420, down = (all.count + 3) / 4
        guard !all.isEmpty, let c = ImageKit.context(width: across * side, height: down * side) else { return nil }
        c.setFillColor(gray: 0.5, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: across * side, height: down * side))
        for (n, i) in all.enumerated() {
            let k = Double(side - 8) / Double(max(i.width, i.height)), w = Double(i.width) * k, h = Double(i.height) * k
            c.draw(i, in: CGRect(x: Double(n % 4 * side) + (Double(side) - w) / 2, y: Double((down - 1 - n / 4) * side) + (Double(side) - h) / 2, width: w, height: h))
        }
        return c.makeImage()
    }

    /// `make:design|reel|motion|upscale|trim` writes a finished video, to be measured on a Mac.
    private static func make(_ what: String, _ folder: URL) async {
        if await still(what, folder) { return }
        if await sheet(what, folder) { return }
        if what == "gallery" { return await gallery(folder) }
        let began = Date()
        do {
            let u: URL
            switch what {
            case _ where what.hasPrefix("design"):
                // `design:Sale_Weekend Sale_1` for a certain one, otherwise the first that moves.
                let id = what.dropFirst(7).replacingOccurrences(of: "_", with: "/")
                guard let p = id.isEmpty ? TemplateLibrary.shared.map({ $0.fresh() }).first(where: \.isAnimated) : Briefs.designs.first(where: { $0.id == id })?.project().fresh() else { throw AppError("no such template") }
                u = try await CanvasRenderer.exportVideo(p)
            case "reel": u = try await ReelMaker(template: ReelTemplate.all[0], clips: photos.map { .photo($0) } + (video.map { [.video($0, VideoInfo(duration: 2))] } ?? []), title: "NEW IN", ending: "Shop now").render { _ in }
            case "motion": let i = photos[0], m = try await inBackground { try PhotoMotion.split(i) }; u = try await m.render(.orbit, seconds: 3, depth: 0.6, size: CGSize(width: 1080, height: 1920)) { _ in }
            case "upscale": u = try await VideoUpscale.run(video!, long: 2560) { _ in }
            default: u = try await VideoKit.export(video!, from: 0.3, to: 1.3) { _ in }
            }
            try? FileManager.default.moveItem(at: u, to: folder.appending(path: what.replacingOccurrences(of: ":", with: "-") + ".mp4"))
            log(String(format: "made %@ in %.1f s", what, Date().timeIntervalSince(began)))
        } catch { log("failed to make \(what): \(error.localizedDescription)") }
    }

    /// `-scroll 3000` moves the longest list of every stop that many points a second for six seconds and counts late screen refreshes.
    private static func scroll(_ speed: Double) async {
        func lists(_ v: UIView) -> [UIScrollView] { (v as? UIScrollView).map { [$0] } ?? [] + v.subviews.flatMap(lists) }
        guard let w = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.keyWindow, let l = lists(w).max(by: { $0.contentSize.height < $1.contentSize.height }) else { return }
        final class Clock: NSObject {
            let step: (Double) -> Void; var last = 0.0, gaps: [Double] = []
            init(_ s: @escaping (Double) -> Void) { step = s }
            @objc func tick(_ d: CADisplayLink) { if last > 0 { gaps.append(d.timestamp - last) }; last = d.timestamp; step(d.timestamp) }
        }
        let from = l.contentOffset.y, began = CACurrentMediaTime()
        let c = Clock { t in l.contentOffset.y = min(from + max(t - began, 0) * speed, max(l.contentSize.height - l.bounds.height, from)) }, d = CADisplayLink(target: c, selector: #selector(Clock.tick))
        d.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120); d.add(to: .main, forMode: .common)
        try? await Task.sleep(for: .seconds(6)); d.invalidate()
        let all = c.gaps.reduce(0, +), late = c.gaps.filter { $0 > 0.0125 }
        log(String(format: "scrolled %.0f of %.0f points: %.0f a second, %d of %d late, longest %.0f ms", l.contentOffset.y - from, l.contentSize.height, Double(c.gaps.count) / max(all, 0.001), late.count, c.gaps.count, (c.gaps.max() ?? 0) * 1000))
    }

    /// Counts how often SwiftUI makes an editor.
    nonisolated(unsafe) private static var made = 0
    static func count() { made += 1 }
    nonisolated static func log(_ s: String) { print("     ", s, used(), "MB"); fflush(stdout) }
    /// `-shadowunits cpu|ane|gpu|all`, to compare what the shadow model runs on.
    nonisolated static var units: MLComputeUnits? {
        switch UserDefaults.standard.string(forKey: "shadowunits") { case "cpu": .cpuOnly; case "ane": .cpuAndNeuralEngine; case "gpu": .cpuAndGPU; case "all": .all; default: nil }
    }
    /// Memory the system counts against the app, in MB.
    nonisolated private static func used() -> Int {
        var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let r = withUnsafeMutablePointer(to: &i) { p in p.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
        return r == KERN_SUCCESS ? Int(i.phys_footprint / 1_048_576) : 0
    }

    private static func open(_ stop: String, _ app: AppModel) {
        let w = stop.split(separator: ":", maxSplits: 1).map(String.init), name = w.count > 1 ? w[1] : ""
        switch w[0] {
        case "tab": app.tab = switch name { case "projects": .projects; case "batch": .batch; case "library": .media; case "settings": .settings; default: .home }
        case "tool": if let t = ToolID(rawValue: name) { app.open(t) }
        case "panel":
            guard let i = photos.first else { return }
            app.editor = AppModel.project(with: i, name: "Check", panel: EditorPanel(rawValue: name))
        case "template":
            // Built-in designs are "Category/Name/0", and "/" can't be in the name of a picture.
            guard let p = TemplateLibrary.shared.first(where: { $0.name == name })?.fresh() ?? Briefs.designs.first(where: { $0.id.replacingOccurrences(of: "/", with: "_") == name })?.project().fresh() else { return print("no template", name) }
            app.editor = EditorSession(project: p)
        // `templates`, `templates:Sale`, `templates:?coffee`
        case "templates": app.tab = .home; app.browse = name.hasPrefix("?") ? TemplateBrowse(search: String(name.dropFirst())) : TemplateBrowse(category: name.isEmpty ? nil : name)
        // As if chosen from the menu of the app's icon.
        case "quick":
            guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene, let i = UIApplication.shared.shortcutItems?.first(where: { $0.type == name }) else { return print("no quick action", name) }
            if scene.delegate?.responds(to: #selector(UIWindowSceneDelegate.windowScene(_:performActionFor:completionHandler:))) != true { print("nobody takes quick actions") }
            (scene.delegate as? any UIWindowSceneDelegate)?.windowScene?(scene, performActionFor: i) { print("quick action", name, $0 ? "taken" : "refused") }
        case "icon":
            // The system asks for a tap afterwards, so the name is also read without waiting for that.
            func now() -> String { UIApplication.shared.alternateIconName ?? "AppIcon" }
            print("icon was", now())
            Task { do { try await UIApplication.shared.setAlternateIconName(name == "AppIcon" ? nil : name); print("icon is", now()) } catch { print("icon failed", error.localizedDescription) } }
            Task { try? await Task.sleep(for: .seconds(2)); print("icon after two seconds", now()) }
        // A panel with a layer of its own kind, such as `text:font`.
        case "text", "shape", "sticker", "symbol", "qr":
            var s = AppModel.project(canvas: CGSize(width: 1080, height: 1080), name: "Check")
            let blue = RGBA.palette[9], middle = CGPoint(x: 540, y: 540)
            let l: Layer = switch w[0] {
            case "text": Layer.text(TextSpec(text: "Your words", fontSize: 180), center: middle)
            case "shape": Layer.shape(ShapeSpec(kind: .blob, fill: .color(blue)), center: middle, size: CGSize(width: 600, height: 600))
            case "sticker": Layer(name: "Sticker", content: .sticker("🎉"), center: middle, size: CGSize(width: 500, height: 500))
            case "symbol": Layer(name: "Icon", content: .symbol("star.fill", blue), center: middle, size: CGSize(width: 500, height: 500))
            default: Layer(name: "Code", content: .qr("https://example.com", .black), center: middle, size: CGSize(width: 600, height: 600))
            }
            s.project.layers = [l]; s.selectLayer = l.id; s.initialPanel = EditorPanel(rawValue: name)
            app.editor = s
        default: break
        }
    }

    /// `-pad 820x1180` lays the app out as on an iPad of that size, for when only a phone is at hand.
    private static func widen() {
        guard let s = value("pad")?.split(separator: "x").compactMap({ Double($0) }), s.count == 2, let w = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.keyWindow else { return }
        w.traitOverrides.userInterfaceIdiom = .pad
        w.traitOverrides.horizontalSizeClass = .regular
        w.traitOverrides.verticalSizeClass = .regular
        w.frame = CGRect(x: 0, y: 0, width: s[0], height: s[1])
    }

    /// Everything on the screen, alerts included.
    private static func picture() -> Data? {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return nil }
        let f = UIGraphicsImageRendererFormat()
        var box = scene.effectiveGeometry.coordinateSpace.bounds
        if value("pad") != nil, let w = scene.keyWindow { box = w.bounds }
        f.scale = 1.5
        return UIGraphicsImageRenderer(bounds: box, format: f).image { _ in for w in scene.windows where !w.isHidden { w.drawHierarchy(in: w.frame, afterScreenUpdates: true) } }.jpegData(compressionQuality: 0.8)
    }
    #else
    static let photos: [CGImage] = [], video: URL? = nil
    static func photo() -> CGImage? { nil }
    static func start(_ app: AppModel) {}
    nonisolated static func log(_ s: @autoclosure () -> String) {}
    static func count() {}
    nonisolated static var units: MLComputeUnits? { nil }
    #endif
}
#if DEBUG
private extension Data { func write(to url: URL) { try? write(to: url, options: .atomic) } }
#endif
