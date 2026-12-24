import AVFoundation
import AVKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Plays one part of a video round and round. Tap to stop and go on.
@Observable
final class LoopPlayer {
    let player = AVPlayer()
    private(set) var playing = false
    private(set) var time = 0.0
    var from = 0.0
    var to = 1.0
    var speed = 1.0 { didSet { if playing { player.rate = Float(speed) } } }
    var muted = false { didSet { player.isMuted = muted } }
    @ObservationIgnored private var watch: Any?
    @ObservationIgnored private var ended: NSObjectProtocol?

    func load(_ url: URL, from: Double = 0, to: Double? = nil) {
        stop()
        let item = AVPlayerItem(url: url)
        item.audioTimePitchAlgorithm = .spectral
        player.replaceCurrentItem(with: item)
        player.actionAtItemEnd = .pause
        self.from = from
        if let to { self.to = to }
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        if watch == nil {
            watch = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] t in MainActor.assumeIsolated { self?.tick(t.seconds) } }
            ended = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil, queue: .main) { [weak self] n in
                let item = n.object as? AVPlayerItem
                MainActor.assumeIsolated { if let self, self.playing, item === self.player.currentItem { self.restart() } }
            }
        }
    }
    private func tick(_ t: Double) { time = t; if playing, t >= to - 0.02 { restart() } }
    private func restart() { player.seek(to: VideoKit.time(from), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in Task { @MainActor [weak self] in if let self, self.playing { self.player.rate = Float(self.speed) } } } }
    func play() { playing = true; if time < from || time >= to - 0.05 { restart() } else { player.rate = Float(speed) } }
    func pause() { playing = false; player.pause() }
    func toggle() { playing ? pause() : play() }
    func seek(_ t: Double) { pause(); time = t; player.seek(to: VideoKit.time(t), toleranceBefore: VideoKit.time(0.03), toleranceAfter: VideoKit.time(0.03)) }
    func stop() { pause(); player.replaceCurrentItem(with: nil) }
    isolated deinit { if let watch { player.removeTimeObserver(watch) }; if let ended { NotificationCenter.default.removeObserver(ended) } }
}

struct LoopView: View {
    let player: LoopPlayer
    var body: some View {
        PlayerLayer(player: player.player).contentShape(Rectangle()).onTapGesture { player.toggle() }
            .overlay { if !player.playing { Image(systemName: "play.fill").font(.title).foregroundStyle(.white).padding(20).background(.black.opacity(0.35), in: Circle()).allowsHitTesting(false) } }
            .accessibilityElement().accessibilityLabel(player.playing ? "Pause" : "Play").accessibilityAddTraits(.isButton)
    }
}
private struct PlayerLayer: UIViewRepresentable {
    let player: AVPlayer
    final class V: UIView { override class var layerClass: AnyClass { AVPlayerLayer.self } }
    func makeUIView(context: Context) -> V { let v = V(); (v.layer as? AVPlayerLayer)?.player = player; return v }
    func updateUIView(_ v: V, context: Context) {}
}

/// The video as a strip of pictures with a handle at each end.
struct RangeStrip: View {
    let url: URL, duration: Double, time: Double
    @Binding var from: Double
    @Binding var to: Double
    var shortest = 0.2
    let scrub: (Double) -> Void
    @State private var pictures: [CGImage] = []

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width - 28, x = { (t: Double) in 14 + w * t / max(duration, 0.01) }
            ZStack(alignment: .leading) {
                HStack(spacing: 0) { ForEach(pictures.indices, id: \.self) { i in Color.clear.overlay { Image(decorative: pictures[i], scale: 1).resizable().scaledToFill() }.clipped() } }
                    .frame(width: w, height: 48).background(Color(.secondarySystemBackground)).clipShape(RoundedRectangle(cornerRadius: 8)).offset(x: 14)
                Rectangle().fill(.black.opacity(0.55)).frame(width: max(x(from) - 14, 0), height: 48).offset(x: 14).allowsHitTesting(false)
                Rectangle().fill(.black.opacity(0.55)).frame(width: max(14 + w - x(to), 0), height: 48).offset(x: x(to)).allowsHitTesting(false)
                RoundedRectangle(cornerRadius: 8).stroke(Color.accentColor, lineWidth: 3).frame(width: max(x(to) - x(from), 2), height: 51).offset(x: x(from)).allowsHitTesting(false)
                Capsule().fill(.white).frame(width: 3, height: 58).shadow(radius: 2).offset(x: x(min(max(time, from), to)) - 1.5).allowsHitTesting(false)
                Color.clear.contentShape(Rectangle()).frame(width: w, height: 48).offset(x: 14).gesture(DragGesture(minimumDistance: 0).onChanged { scrub(min(max($0.location.x / w * duration, from), to)) })
                handle("chevron.left", "Start").offset(x: x(from) - 14).gesture(DragGesture(coordinateSpace: .named("strip")).onChanged { from = min(max(($0.location.x - 14) / w * duration, 0), to - shortest); scrub(from) })
                handle("chevron.right", "End").offset(x: x(to)).gesture(DragGesture(coordinateSpace: .named("strip")).onChanged { to = max(min(($0.location.x - 14) / w * duration, duration), from + shortest); scrub(to) })
            }.frame(height: 60).coordinateSpace(.named("strip"))
        }
        .frame(height: 60)
        .task(id: url) { pictures = await VideoKit.strip(url, count: 10) }
    }
    private func handle(_ symbol: String, _ label: String) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: label == "Start" ? 8 : 0, bottomLeadingRadius: label == "Start" ? 8 : 0, bottomTrailingRadius: label == "End" ? 8 : 0, topTrailingRadius: label == "End" ? 8 : 0).fill(Color.accentColor).frame(width: 14, height: 51)
            .overlay { Image(systemName: symbol).font(.system(size: 9, weight: .black)).foregroundStyle(.white) }.contentShape(Rectangle().inset(by: -12)).accessibilityLabel(label)
    }
}

/// Save and share for a finished video or GIF. Adds it to the library once.
struct MovieActions: View {
    let url: URL, tool: ToolID
    var kind = MediaItem.Kind.video
    var prompt: String? = nil
    @State private var saved = false
    @State private var error: String?
    var body: some View {
        HStack(spacing: 10) {
            Button {
                Task {
                    do { if kind == .gif { try await MediaIO.saveImageData(Data(contentsOf: url)) } else { try await MediaIO.saveVideo(url) }; saved = true; Haptics.success() } catch { self.error = error.localizedDescription }
                }
            } label: { Label(saved ? "Saved" : "Save", systemImage: saved ? "checkmark" : "arrow.down.to.line").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
            ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
        }
        .controlSize(.large)
        .task(id: url) { saved = false; MediaStore.shared.addFile(url, kind: kind, tool: tool.title, prompt: prompt) }
        .alert("Couldn't save", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK", role: .cancel) {} } message: { Text(error ?? "") }
    }
}

struct VideoDropZone: View {
    var title = "Choose a video", subtitle = ""
    let pick: (URL) -> Void
    @State private var item: PhotosPickerItem?
    @State private var loading = false
    var body: some View {
        PhotosPicker(selection: $item, matching: .videos) {
            VStack(spacing: 14) { if loading { ProgressView() } else { Image(systemName: "video.badge.plus").font(.system(size: 44, weight: .light)) }; Text(loading ? "Loading" : title).font(.headline); Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, minHeight: 220).padding()
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [7, 6])).foregroundStyle(.tertiary)).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(loading)
        .onAppear { if let v = Check.video { pick(v) } }
        .onChange(of: item) { _, new in guard let new else { return }; loading = true; Task { if let u = await MediaIO.loadMovie(new) { pick(u) }; loading = false; item = nil } }
    }
}

// MARK: - Trim, speed and GIF

struct VideoScreen: View {
    let tool: ToolID
    @State private var url: URL?
    @State private var info = VideoInfo()
    @State private var player = LoopPlayer()
    @State private var from = 0.0
    @State private var to = 1.0
    @State private var speed = 1.0
    @State private var sound = true
    @State private var fps = 12.0
    @State private var side = 480.0
    @State private var bounce = false
    @State private var made: URL?
    @State private var progress = 0.0
    @State private var busy: String?
    @State private var error: String?
    @State private var work: Task<Void, Never>?
    private var gif: Bool { tool == .videoToGIF }
    private var length: Double { (to - from) / speed }

    var body: some View {
        ToolScreen(tool: tool, busy: busy.map { "\($0) \(Int(progress * 100)) %" }, error: $error) {
            if let url {
                VStack(spacing: 14) {
                    Group { if let made, gif { GIFView(url: made) } else { LoopView(player: player) } }.aspectRatio(info.size, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).frame(maxWidth: .infinity, maxHeight: .infinity)
                    HStack { Text(clock(length)).font(.title3.monospacedDigit().weight(.semibold)); Text("of \(clock(info.duration))").font(.footnote.monospacedDigit()).foregroundStyle(.secondary); Spacer(); if gif, length > 10 { Text("GIFs stop at 10 seconds").font(.caption).foregroundStyle(.orange) } }
                    RangeStrip(url: url, duration: info.duration, time: player.time, from: $from, to: $to) { player.seek($0) }
                    if tool != .trimVideo {
                        LabeledSlider(title: "Speed", value: Binding(get: { log2(speed) }, set: { let v = pow(2, $0); speed = abs(v - 1) < 0.06 ? 1 : (v * 20).rounded() / 20 }), range: -2...(gif ? 2 : 4), format: { _ in String(format: speed < 10 ? "%.2g×" : "%.0f×", speed) })
                        HStack { ForEach(gif ? [0.5, 1, 2] : [0.25, 0.5, 1, 2, 4, 8, 16], id: \.self) { s in Button(s < 1 ? String(format: "%.2g×", s) : "\(Int(s))×") { speed = s }.font(.footnote.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 32).background(speed == s ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule()).foregroundStyle(speed == s ? .white : .primary).buttonStyle(.plain) } }
                    }
                    if gif {
                        HStack {
                            Picker("Size", selection: $side) { Text("Small").tag(320.0); Text("Medium").tag(480.0); Text("Large").tag(640.0) }.pickerStyle(.segmented)
                            Picker("Frames", selection: $fps) { ForEach([8.0, 12, 20], id: \.self) { Text("\(Int($0)) fps").tag($0) } }
                        }
                        Toggle("Play forwards, then backwards", isOn: $bounce).font(.subheadline)
                    } else if info.sound { Toggle("Keep the sound", isOn: $sound).font(.subheadline) }
                    if let made { MovieActions(url: made, tool: tool, kind: gif ? .gif : .video) } else {
                        Button { run(url) } label: { Label(gif ? "Make GIF" : "Finish", systemImage: gif ? "photo.stack" : "checkmark").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).controlSize(.large)
                    }
                }.padding(.horizontal).padding(.bottom, 10)
            } else { VStack { VideoDropZone(subtitle: tool.subtitle) { load($0) }; Spacer() }.padding() }
        } trailing: { if url != nil { if busy != nil { Button("Cancel") { work?.cancel() } } else { Button("New video") { player.stop(); url = nil; made = nil } } } }
        .onChange(of: [from, to, speed, fps, side, sound ? 1 : 0, bounce ? 1 : 0]) { made = nil; player.from = from; player.to = to; player.speed = speed; player.muted = !sound }
        .onDisappear { player.stop(); work?.cancel() }
    }

    private func clock(_ s: Double) -> String { s < 60 ? String(format: "%.1f s", s) : String(format: "%d:%04.1f", Int(s) / 60, s.truncatingRemainder(dividingBy: 60)) }
    private func load(_ u: URL) {
        Task {
            do {
                info = try await VideoKit.info(u)
                from = 0; to = gif ? min(info.duration, 4) : info.duration
                speed = tool == .videoSpeed ? 2 : 1
                url = u
                player.load(u, from: 0, to: to)
                player.speed = speed
                player.play()
            } catch { self.error = error.localizedDescription }
        }
    }
    private func run(_ u: URL) {
        let a = from, b = gif ? min(to, from + 10 * speed) : to, s = speed, keep = sound && info.sound, f = fps, w = side, back = bounce, isGIF = gif
        progress = 0
        busy = gif ? "Making the GIF" : "Writing the video"
        work = Task {
            defer { busy = nil }
            do {
                let tell: @Sendable (Double) -> Void = { p in Task { @MainActor in progress = p } }
                made = isGIF ? try await VideoKit.gif(u, from: a, to: b, speed: s, fps: f, side: w, bounce: back, progress: tell) : try await VideoKit.export(u, from: a, to: b, speed: s, sound: keep, progress: tell)
                Haptics.success()
            } catch is CancellationError {} catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
}

/// Plays an animated GIF.
struct GIFView: UIViewRepresentable {
    let url: URL
    final class V: UIImageView {
        var shown: URL?
        override var intrinsicContentSize: CGSize { CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric) }
    }
    func makeUIView(context: Context) -> V { let v = V(); v.contentMode = .scaleAspectFit; return v }
    func updateUIView(_ v: V, context: Context) {
        guard v.shown != url else { return }
        v.shown = url
        CGAnimateImageAtURLWithBlock(url as CFURL, nil) { [weak v] _, image, stop in
            MainActor.assumeIsolated { if let v, v.shown == url { v.image = UIImage(cgImage: image) } else { stop.pointee = true } }
        }
    }
}

// MARK: - Reels

struct ReelsScreen: View {
    @State private var template = ReelTemplate.all[0]
    @State private var picked: [PhotosPickerItem] = []
    @State private var clips: [ReelClip] = []
    @State private var faces: [CGImage] = []
    @State private var title = ReelTemplate.all[0].title
    @State private var ending = ReelTemplate.all[0].ending
    @State private var music = true
    @State private var song: URL?
    @State private var choosing = false
    @State private var made: URL?
    @State private var player = LoopPlayer()
    @State private var progress = 0.0
    @State private var busy: String?
    @State private var error: String?
    @State private var work: Task<Void, Never>?

    var body: some View {
        ToolScreen(tool: .reels, busy: busy, error: $error) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let made {
                        LoopView(player: player).aspectRatio(9.0 / 16, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous)).frame(maxWidth: .infinity).frame(height: 420)
                        MovieActions(url: made, tool: .reels)
                    }
                    Text("Template").font(.headline)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(ReelTemplate.all) { t in
                                let on = t == template
                                Button { if title == template.title { title = t.title }; if ending == template.ending { ending = t.ending }; template = t; stale() } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(alignment: .bottom, spacing: 2) { ForEach(t.shots.indices, id: \.self) { i in RoundedRectangle(cornerRadius: 2).fill(on ? .white : Color.accentColor).frame(width: t.shots[i].beats * 7, height: 14 + Double(i % 3) * 6) } }.frame(height: 30)
                                        Text(t.name).font(.subheadline.weight(.semibold))
                                        Text("\(t.shots.count) clips, \(Int(t.seconds.rounded())) s").font(.caption).opacity(0.7)
                                    }.padding(12).background(on ? Color.accentColor : Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous)).foregroundStyle(on ? .white : .primary)
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    HStack { Text("Clips").font(.headline); Spacer(); PhotosPicker(selection: $picked, maxSelectionCount: 30, selectionBehavior: .ordered, matching: .any(of: [.images, .videos])) { Text(clips.isEmpty ? "Choose" : "Change") } }
                    if faces.isEmpty { Text("Photos and videos, in the order you tap them.").font(.footnote).foregroundStyle(.secondary) } else {
                        ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { ForEach(faces.indices, id: \.self) { i in Image(decorative: faces[i], scale: 1).resizable().scaledToFill().frame(width: 58, height: 86).clipShape(RoundedRectangle(cornerRadius: 10)) } } }
                        if clips.count < template.shots.count { Text("\(template.shots.count - clips.count) more would fill it. Until then the first ones come back.").font(.footnote).foregroundStyle(.secondary) }
                    }
                    Text("Words").font(.headline)
                    TextField("Title", text: $title).textFieldStyle(.roundedBorder)
                    TextField("Ending (optional)", text: $ending).textFieldStyle(.roundedBorder)
                    Toggle("Music", isOn: $music)
                    if music { HStack { Text(song?.deletingPathExtension().lastPathComponent ?? "\(template.music.rawValue), made for this template").font(.footnote).foregroundStyle(.secondary).lineLimit(1); Spacer(); if song != nil { Button("Reset") { song = nil; stale() } }; Button("Choose a file") { choosing = true } }.font(.footnote) }
                    Button { run() } label: { Label(made == nil ? "Make the reel" : "Make it again", systemImage: "play.rectangle.on.rectangle").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).controlSize(.large).disabled(clips.isEmpty)
                }.padding()
            }.scrollDismissesKeyboard(.interactively)
        } trailing: { if busy != nil { Button("Cancel") { work?.cancel() } } }
        .onChange(of: picked) { load() }
        .onAppear { if clips.isEmpty, !Check.photos.isEmpty { clips = Check.photos.map { .photo($0) }; faces = Check.photos } }
        .onChange(of: [title, ending]) { stale() }
        .onChange(of: music) { stale() }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.audio]) { r in
            guard let u = try? r.get(), u.startAccessingSecurityScopedResource() else { return }
            defer { u.stopAccessingSecurityScopedResource() }
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(u.lastPathComponent)
            try? FileManager.default.removeItem(at: copy)
            if (try? FileManager.default.copyItem(at: u, to: copy)) != nil { song = copy; stale() }
        }
        .onDisappear { player.stop(); work?.cancel() }
    }

    private func stale() { if made != nil { made = nil; player.stop() } }
    private func load() {
        guard !picked.isEmpty else { return }
        let p = picked
        busy = "Loading clips"
        stale()
        Task {
            var c: [ReelClip] = [], f: [CGImage] = []
            for i in p {
                if i.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }), let u = await MediaIO.loadMovie(i), let n = try? await VideoKit.info(u) { c.append(.video(u, n)); if let s = await VideoKit.poster(u, side: 200) { f.append(s) } }
                else if let i = await MediaIO.loadImage(i, maxPixelSize: 2400) { c.append(.photo(i)); f.append(ImageKit.downscaled(i, maxSide: 200)) }
            }
            clips = c; faces = f; picked = []; busy = nil
            if c.isEmpty { error = "None of these could be read." }
        }
    }
    private func run() {
        let m = ReelMaker(template: template, clips: clips, title: title, ending: ending, song: song, music: music)
        progress = 0
        busy = "Making the reel"
        player.pause()
        work = Task {
            defer { busy = nil }
            do {
                let u = try await m.render { p in Task { @MainActor in if busy != nil { busy = "Making the reel \(Int(p * 100)) %" } } }
                made = u
                player.load(u, from: 0, to: try await VideoKit.info(u).duration)
                player.play()
                Haptics.success()
            } catch is CancellationError {} catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
}

// MARK: - Photo to video

struct PhotoToVideoScreen: View {
    @State private var image: CGImage?
    @State private var end: CGImage?
    @State private var cloud = AppSettings.shared.hasCloudKey
    @State private var motion: PhotoMotion?
    @State private var move = PhotoMotion.Move.push
    @State private var depth = 0.6
    @State private var seconds = 5.0
    @State private var words = ""
    @State private var long = false
    @State private var sharp = true
    @State private var made: URL?
    @State private var player = LoopPlayer()
    @State private var start = Date()
    @State private var busy: String?
    @State private var error: String?
    @State private var work: Task<Void, Never>?

    var body: some View {
        PhotoTool(tool: .aiVideo, busy: busy, error: $error, image: $image, hint: "A camera move on this device, or real motion from a cloud model", changed: { load($0) }) {
            if made != nil { LoopView(player: player).aspectRatio(image.map { ImageKit.size($0) } ?? CGSize(width: 1, height: 1), contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)) }
            else if let motion, !cloud, let image {
                // The move plays live before anything is written.
                TimelineView(.animation) { t in
                    let u = t.date.timeIntervalSince(start).truncatingRemainder(dividingBy: seconds) / seconds, box = fitted(ImageKit.size(image), in: CGSize(width: 720, height: 720))
                    CIView(image: motion.frame(move, u, depth: depth, size: box), size: box).aspectRatio(box, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            } else if let image { ImagePreview(image: image) }
        } controls: {
            if AppSettings.shared.hasCloudKey { Picker("Made by", selection: $cloud) { Text("Camera move").tag(false); Text("Cloud AI").tag(true) }.pickerStyle(.segmented) }
            if cloud {
                HStack(alignment: .top, spacing: 14) {
                    ImageSlot(title: "End picture", image: end, onPick: { end = $0; stale() }, onClear: { end = nil; stale() })
                    VStack(spacing: 10) { Picker("Length", selection: $long) { Text("6 s").tag(false); Text("10 s").tag(true) }.pickerStyle(.segmented); Picker("Quality", selection: $sharp) { Text("512p").tag(false); Text("768p").tag(true) }.pickerStyle(.segmented) }
                }
                TextField("What happens? For example: steam rises, the camera moves closer", text: $words, axis: .vertical).lineLimit(1...3).textFieldStyle(.roundedBorder)
            } else {
                ChipRow(items: PhotoMotion.Move.allCases, title: \.rawValue, selection: Binding(get: { move }, set: { move = $0 ?? move; start = Date(); stale() })).padding(.horizontal, -16)
                if motion?.front != nil { LabeledSlider(title: "Depth", value: Binding(get: { depth }, set: { depth = $0; stale() }), range: 0...1) } else if motion != nil { Text("No subject stood out, so the whole photo moves as one.").font(.footnote).foregroundStyle(.secondary) }
                Picker("Length", selection: Binding(get: { seconds }, set: { seconds = $0; stale() })) { ForEach([3.0, 5, 8], id: \.self) { Text("\(Int($0)) s").tag($0) } }.pickerStyle(.segmented)
            }
            if let made { MovieActions(url: made, tool: .aiVideo, prompt: cloud ? words : nil) } else {
                Button { run() } label: { Label("Make the video", systemImage: "video").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).controlSize(.large).disabled(cloud ? words.trimmingCharacters(in: .whitespaces).isEmpty : motion == nil)
                if !AppSettings.shared.hasCloudKey { Text("With a fal.ai key in Settings, a cloud model can also make things in the photo move.").font(.caption).foregroundStyle(.secondary) }
            }
        }
        .onDisappear { player.stop(); work?.cancel() }
    }

    private func stale() { if made != nil { made = nil; player.stop() } }
    private func load(_ i: CGImage) {
        stale(); motion = nil; start = Date()
        busy = "Finding what is near and far"
        Task { motion = try? await inBackground { try PhotoMotion.split(i) }; busy = nil }
    }
    private func run() {
        guard let image else { return }
        let useCloud = cloud, prompt = words, last = end, d = long ? "10" : "6", q = sharp ? "768P" : "512P", m = motion, mv = move, dp = depth, s = seconds
        busy = useCloud ? "Making the video. This can take a few minutes" : "Writing the video"
        work = Task {
            defer { busy = nil }
            do {
                let u: URL
                if useCloud { u = try await CloudAI.current().video(start: image, end: last, prompt: prompt, duration: d, resolution: q) } else {
                    guard let m else { return }
                    let k = min(1920 / Double(max(image.width, image.height)), 3), size = CGSize(width: Double(image.width) * k, height: Double(image.height) * k)
                    u = try await m.render(mv, seconds: s, depth: dp, size: size) { p in Task { @MainActor in if busy != nil { busy = "Writing the video \(Int(p * 100)) %" } } }
                }
                made = u
                player.load(u, from: 0, to: try await VideoKit.info(u).duration)
                player.play()
                Haptics.success()
            } catch is CancellationError {} catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
}

/// Draws a Core Image picture straight on the graphics chip.
struct CIView: UIViewRepresentable {
    let image: CIImage, size: CGSize
    final class V: UIView { override class var layerClass: AnyClass { CAMetalLayer.self } }
    final class Pen { let device = MTLCreateSystemDefaultDevice(); lazy var queue = device?.makeCommandQueue(); lazy var context = queue.map { CIContext(mtlCommandQueue: $0, options: [.cacheIntermediates: false]) } }
    func makeCoordinator() -> Pen { Pen() }
    func makeUIView(context: Context) -> V {
        let v = V(), l = v.layer as? CAMetalLayer
        l?.device = context.coordinator.device; l?.framebufferOnly = false; l?.pixelFormat = .bgra8Unorm; l?.colorspace = ImageKit.sRGB; l?.contentsGravity = .resizeAspect
        return v
    }
    func updateUIView(_ v: V, context: Context) {
        guard let l = v.layer as? CAMetalLayer else { return }
        let px = CGSize(width: size.width.rounded(), height: size.height.rounded())
        if l.drawableSize != px { l.drawableSize = px }
        guard let q = context.coordinator.queue, let c = context.coordinator.context, let d = l.nextDrawable(), let b = q.makeCommandBuffer() else { return }
        let target = CIRenderDestination(width: Int(px.width), height: Int(px.height), pixelFormat: .bgra8Unorm, commandBuffer: b) { d.texture }
        target.colorSpace = ImageKit.sRGB
        target.isFlipped = true
        _ = try? c.startTask(toRender: image, from: CGRect(origin: .zero, size: px), to: target, at: .zero)
        b.present(d)
        b.commit()
    }
}

// MARK: - Presenter

struct PresenterScreen: View {
    nonisolated struct Look: Hashable, Sendable { var name: String, words: String }
    private static let looks = [Look(name: "Woman, thirties", words: "a woman in her thirties"), Look(name: "Man, thirties", words: "a man in his thirties"), Look(name: "Woman, fifties", words: "a woman in her fifties"), Look(name: "Man, fifties", words: "a man in his fifties"), Look(name: "Cartoon fox", words: "a friendly 3D cartoon fox")]
    private static let places = ["Bright studio", "Living room", "Office", "Kitchen", "Outdoors"]
    private static let voices = ["Wise_Woman", "Friendly_Person", "Deep_Voice_Man", "Calm_Woman", "Casual_Guy", "Patient_Man", "Determined_Man", "Elegant_Man"]
    @State private var own = false
    @State private var agreed = false
    @State private var portrait: CGImage?
    @State private var look: Look? = looks[0]
    @State private var place: String? = places[0]
    @State private var product = ""
    @State private var script = ""
    @State private var voice = voices[0]
    @State private var speed = 1.0
    @State private var recorder = VoiceRecorder()
    @State private var recorded = false
    @State private var made: URL?
    @State private var player = LoopPlayer()
    @State private var busy: String?
    @State private var error: String?
    @State private var work: Task<Void, Never>?
    private var words: Int { script.split(whereSeparator: \.isWhitespace).count }

    var body: some View {
        ToolScreen(tool: .aiActors, busy: busy, error: $error) {
            if !AppSettings.shared.hasCloudKey { ScrollView { Image(systemName: ToolID.aiActors.symbol).font(.system(size: 44, weight: .light)).padding(.top, 40); Text(ToolID.aiActors.subtitle).font(.headline).padding(); CloudKeyCard() } } else {
                Form {
                    if let made {
                        Section { LoopView(player: player).frame(height: 380); MovieActions(url: made, tool: .aiActors, prompt: script) } footer: { Text("This video was made by AI. Most platforms ask you to label it when you post it.") }
                    }
                    Section("Presenter") {
                        Picker("Presenter", selection: $own) { Text("Invented").tag(false); Text("My portrait").tag(true) }.pickerStyle(.segmented)
                        if own { Toggle("This is me, or an adult who agreed to it", isOn: $agreed).font(.subheadline) } else {
                            ChipRow(items: Self.looks, title: \.name, selection: $look).listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                            ChipRow(items: Self.places, title: { $0 }, selection: $place).listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                            Button(portrait == nil ? "Create the presenter" : "Create another") { invent() }
                        }
                        HStack { if let portrait { Image(decorative: portrait, scale: 1).resizable().scaledToFit().frame(maxHeight: 200).clipShape(RoundedRectangle(cornerRadius: 12)) }; if own { PhotoPickButton(onPick: { portrait = $0 }) { Label(portrait == nil ? "Choose a portrait" : "Change", systemImage: "person.crop.square") } } }
                    }
                    Section {
                        if Writer.isAvailable { HStack { TextField("What is it about?", text: $product); Button("Write it") { write() }.disabled(product.isEmpty) } }
                        TextField("What the presenter says", text: $script, axis: .vertical).lineLimit(3...8)
                        Button { record() } label: { Label(recorder.recording ? "Stop, \(Int(recorder.seconds)) s" : recorded ? "Record again" : "Say it yourself", systemImage: recorder.recording ? "stop.circle.fill" : "mic") }.foregroundStyle(recorder.recording ? .red : .accentColor)
                        if recorded { Toggle("Use my recording as the voice", isOn: $recorded) }
                    } header: { Text("Script") } footer: { Text(words > 75 ? "About \(words / 5 * 2) seconds. The limit is 30 seconds, so shorten it." : "About \(max(words * 2 / 5, 0)) seconds. Up to 30 seconds.") }
                    if !recorded { Section("Voice") { Picker("Voice", selection: $voice) { ForEach(Self.voices, id: \.self) { Text($0.replacingOccurrences(of: "_", with: " ").capitalized).tag($0) } }; LabeledSlider(title: "Pace", value: $speed, range: 0.7...1.4, format: { String(format: "%.1f×", $0) }) } }
                    Section { Button { run() } label: { Label("Make the video", systemImage: "person.wave.2").frame(maxWidth: .infinity) }.disabled(portrait == nil || (own && !agreed) || (!recorded && script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) || words > 75) }
                }.scrollDismissesKeyboard(.interactively)
            }
        } trailing: { if busy != nil { Button("Cancel") { work?.cancel() } } }
        .onChange(of: own) { portrait = nil; agreed = false }
        .onDisappear { player.stop(); recorder.stop(); work?.cancel() }
    }

    private func go(_ label: String, _ f: @escaping () async throws -> Void) {
        busy = label
        work = Task { defer { busy = nil }; do { try await f(); Haptics.success() } catch is CancellationError {} catch { if !Task.isCancelled { self.error = error.localizedDescription } } }
    }
    private func invent() {
        let who = look?.words ?? Self.looks[0].words, at = (place ?? Self.places[0]).lowercased()
        go("Creating the presenter") { portrait = try await CloudAI.current().generate("Vertical photo of \(who), an invented person who resembles nobody famous, everyday clothes, upper body, facing the camera with a friendly neutral expression and closed mouth, hands relaxed, \(at) in the background, soft light, sharp.", style: .photo, aspect: "9:16")[0] }
    }
    private func write() { go("Writing the script") { script = try await Writer.write(instructions: "You write spoken scripts for short adverts. Only the words to say, no stage directions, at most 55 words. Use only the facts you are given.", prompt: "Write the script about: \(product)") } }
    private func record() {
        if recorder.recording {
            recorder.stop()
            guard let u = recorder.url else { return }
            recorded = true
            go("Reading your recording") { if let t = try? await Transcriber.transcribe(u) { script = t } }
        } else { Task { do { try await recorder.start() } catch { self.error = error.localizedDescription } } }
    }
    private func run() {
        guard let portrait else { return }
        let text = script, v = voice, s = speed, file = recorded ? recorder.url : nil
        player.pause()
        go("Making the video. This can take several minutes") {
            let ai = try CloudAI.current(), audio: String
            if let file { audio = "data:audio/mp4;base64," + (try Data(contentsOf: file)).base64EncodedString() } else { audio = try await ai.speech(text, voice: v, speed: s).absoluteString }
            let u = try await ai.talkingVideo(portrait: portrait, audio: audio)
            made = u
            player.load(u, from: 0, to: try await VideoKit.info(u).duration)
            player.play()
        }
    }
}

@Observable
final class VoiceRecorder {
    private(set) var recording = false
    private(set) var seconds = 0.0
    private(set) var url: URL?
    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var clock: Task<Void, Never>?

    func start() async throws {
        guard await AVAudioApplication.requestRecordPermission() else { throw AppError("Allow the microphone for PixelCraft in Settings to record your voice.") }
        try AVAudioSession.sharedInstance().setCategory(.playAndRecord, options: [.defaultToSpeaker])
        try AVAudioSession.sharedInstance().setActive(true)
        let u = TempFiles.newURL("m4a"), r = try AVAudioRecorder(url: u, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 96000])
        // The talking-video model takes at most 30 seconds.
        guard r.record(forDuration: 29) else { throw AppError("The recording could not start.") }
        url = u; recorder = r; recording = true; seconds = 0
        clock = Task { while !Task.isCancelled, r.isRecording { seconds = r.currentTime; try? await Task.sleep(for: .milliseconds(200)) }; if !Task.isCancelled { stop() } }
    }
    func stop() {
        guard recording else { return }
        recorder?.stop(); recorder = nil; clock?.cancel(); clock = nil; recording = false
        try? AVAudioSession.sharedInstance().setCategory(.playback)
    }
}
