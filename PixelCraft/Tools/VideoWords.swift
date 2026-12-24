import AVFoundation
import SwiftUI

/// Sends a short clip and a sentence to a hosted model and gets the changed clip back.
struct VideoWordsScreen: View {
    @Environment(AppModel.self) private var app
    @State private var url: URL?
    @State private var info = VideoInfo()
    @State private var player = LoopPlayer()
    @State private var from = 0.0
    @State private var to = 5.0
    @State private var words = ""
    @State private var sound = true
    @State private var made: URL?
    @State private var busy: String?
    @State private var error: String?
    @State private var work: Task<Void, Never>?
    private static let ideas = ["Make it snow", "Turn it into a watercolour painting", "Change the background to a beach at sunset", "Make it night with city lights", "Remove the people in the background"]
    /// What the model takes.
    private static let least = 3.0, most = 10.0

    var body: some View {
        ToolScreen(tool: .videoWords, busy: busy, error: $error) {
            if !AppSettings.shared.hasCloudKey { VStack { CloudKeyCard(); Spacer() } } else if let url {
                VStack(spacing: 14) {
                    LoopView(player: player).aspectRatio(info.size, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).frame(maxWidth: .infinity, maxHeight: .infinity)
                    if let made { MovieActions(url: made, tool: .videoWords, prompt: words) } else {
                        RangeStrip(url: url, duration: info.duration, time: player.time, from: $from, to: $to, shortest: Self.least) { player.seek($0) }
                        Text(String(format: "%.1f seconds, up to %.0f", to - from, Self.most)).font(.footnote.monospacedDigit()).foregroundStyle(to - from > Self.most + 0.05 ? .orange : .secondary)
                        ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { ForEach(Self.ideas, id: \.self) { i in Button(i) { words = i }.font(.footnote).padding(.horizontal, 12).frame(height: 34).background(Color(.secondarySystemBackground), in: Capsule()).buttonStyle(.plain) } } }
                        if info.sound { Toggle("Keep the sound", isOn: $sound).font(.subheadline) }
                        PromptBar(text: $words, placeholder: "What should change?", disabled: to - from > Self.most + 0.05) { run(url) }
                    }
                }.padding(.horizontal).padding(.bottom, 10)
            } else { VStack { VideoDropZone(subtitle: "A clip of at least \(Int(Self.least)) seconds") { load($0) }; Spacer() }.padding() }
        } trailing: { if url != nil { if busy != nil { Button("Cancel") { work?.cancel() } } else { Button(made == nil ? "New video" : "Again") { if made == nil { player.stop(); url = nil } else { made = nil; play() } } } } }
        .onChange(of: [from, to]) { player.from = from; player.to = to }
        .onDisappear { player.stop(); work?.cancel() }
    }

    private func play() { if let url { player.load(url, from: from, to: to); player.play() } }
    private func load(_ u: URL) {
        Task {
            do {
                let i = try await VideoKit.info(u)
                guard i.duration >= Self.least else { throw AppError("This clip is shorter than \(Int(Self.least)) seconds.") }
                guard min(i.size.width, i.size.height) >= 720 else { throw AppError("This clip is smaller than the model accepts (720 pixels on the short side). Enlarge it with Upscale Video first.") }
                info = i; made = nil; from = 0; to = min(i.duration, 5); url = u
                play()
            } catch { self.error = error.localizedDescription }
        }
    }
    private func run(_ u: URL) {
        let a = from, b = to, prompt = words, keep = sound && info.sound, large = max(info.size.width, info.size.height) > 1920
        busy = "Preparing the clip"
        player.pause()
        work = Task {
            defer { busy = nil }
            do {
                let clip = try await VideoKit.export(u, from: a, to: b, sound: keep, preset: large ? AVAssetExportPreset1920x1080 : AVAssetExportPresetHighestQuality) { _ in }
                busy = "Changing the video. This can take several minutes."
                let done = try await CloudAI.current().editVideo(clip, prompt: prompt, keepSound: keep)
                made = done
                player.load(done, from: 0, to: try await VideoKit.info(done).duration)
                player.play()
                Haptics.success()
            } catch is CancellationError {} catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
}
