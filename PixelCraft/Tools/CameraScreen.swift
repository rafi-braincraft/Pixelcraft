@preconcurrency import AVFoundation
import SwiftUI

/// The device camera: photos, videos, zoom, focus and flash.
@Observable
final class CameraModel: NSObject {
    enum State { case starting, ready, denied, missing }
    private(set) var state = State.starting
    private(set) var front = false
    private(set) var recording = false
    private(set) var seconds = 0.0
    private(set) var zoom = 1.0
    var flash = false
    var photo: CGImage?
    var movie: URL?
    var error: String?
    @ObservationIgnored nonisolated let session = AVCaptureSession()
    @ObservationIgnored private nonisolated let queue = DispatchQueue(label: "camera")
    @ObservationIgnored private nonisolated let stills = AVCapturePhotoOutput()
    @ObservationIgnored private nonisolated let movies = AVCaptureMovieFileOutput()
    @ObservationIgnored private nonisolated(unsafe) var input: AVCaptureDeviceInput?
    @ObservationIgnored private var turn: AVCaptureDevice.RotationCoordinator?
    @ObservationIgnored private var clock: Task<Void, Never>?
    @ObservationIgnored weak var layer: AVCaptureVideoPreviewLayer?

    func start(front: Bool) async {
        self.front = front
        guard await AVCaptureDevice.requestAccess(for: .video) else { state = .denied; return }
        await configure()
    }
    func stop() { if recording { movies.stopRecording() }; clock?.cancel(); let s = session; queue.async { s.stopRunning() } }
    func flip() { front.toggle(); Task { await configure() } }

    private func configure() async {
        let front = front, s = session, stills = stills, movies = movies
        let device: AVCaptureDevice? = await withCheckedContinuation { c in
            queue.async {
                let kinds: [AVCaptureDevice.DeviceType] = [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
                let d = AVCaptureDevice.DiscoverySession(deviceTypes: kinds, mediaType: .video, position: front ? .front : .back).devices.first
                guard let d, let i = try? AVCaptureDeviceInput(device: d) else { c.resume(returning: nil); return }
                s.beginConfiguration()
                s.sessionPreset = .high
                if let old = self.input { s.removeInput(old) }
                if s.canAddInput(i) { s.addInput(i); self.input = i }
                if !s.outputs.contains(stills), s.canAddOutput(stills) { s.addOutput(stills) }
                if !s.outputs.contains(movies), s.canAddOutput(movies) { s.addOutput(movies) }
                if let big = d.activeFormat.supportedMaxPhotoDimensions.last { stills.maxPhotoDimensions = big }
                stills.maxPhotoQualityPrioritization = .quality
                s.commitConfiguration()
                // The plain wide lens is "1×" on phones that also have an ultra wide one.
                if let first = d.virtualDeviceSwitchOverVideoZoomFactors.first, d.constituentDevices.contains(where: { $0.deviceType == .builtInUltraWideCamera }), (try? d.lockForConfiguration()) != nil { d.videoZoomFactor = CGFloat(truncating: first); d.unlockForConfiguration() }
                if !s.isRunning { s.startRunning() }
                c.resume(returning: d)
            }
        }
        guard let device else { state = .missing; return }
        zoom = 1
        turn = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: layer)
        if let layer, let c = layer.connection, let a = turn?.videoRotationAngleForHorizonLevelPreview, c.isVideoRotationAngleSupported(a) { c.videoRotationAngle = a }
        state = .ready
    }

    private var base: Double { guard let d = input?.device, d.constituentDevices.contains(where: { $0.deviceType == .builtInUltraWideCamera }), let f = d.virtualDeviceSwitchOverVideoZoomFactors.first else { return 1 }; return Double(truncating: f) }
    var widest: Double { 1 / base }
    func zoom(to z: Double) {
        guard let d = input?.device, (try? d.lockForConfiguration()) != nil else { return }
        zoom = min(max(z, 1 / base), 10)
        d.videoZoomFactor = min(max(zoom * base, d.minAvailableVideoZoomFactor), d.maxAvailableVideoZoomFactor)
        d.unlockForConfiguration()
    }
    func focus(_ p: CGPoint) {
        guard let d = input?.device, let at = layer?.captureDevicePointConverted(fromLayerPoint: p), (try? d.lockForConfiguration()) != nil else { return }
        if d.isFocusPointOfInterestSupported { d.focusPointOfInterest = at; d.focusMode = .continuousAutoFocus }
        if d.isExposurePointOfInterestSupported { d.exposurePointOfInterest = at; d.exposureMode = .continuousAutoExposure }
        d.unlockForConfiguration()
    }
    private func level(_ o: AVCaptureOutput) {
        guard let c = o.connection(with: .video) else { return }
        if let a = turn?.videoRotationAngleForHorizonLevelCapture, c.isVideoRotationAngleSupported(a) { c.videoRotationAngle = a }
        if c.isVideoMirroringSupported { c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = front }
    }
    func shoot() {
        guard state == .ready, !recording else { return }
        level(stills)
        let s = AVCapturePhotoSettings()
        s.maxPhotoDimensions = stills.maxPhotoDimensions
        s.photoQualityPrioritization = .quality
        if flash, stills.supportedFlashModes.contains(.on) { s.flashMode = .on }
        stills.capturePhoto(with: s, delegate: self)
    }
    func record() {
        guard state == .ready, !recording else { return }
        Task {
            // Sound is asked for only when a video is made. Without it the video is silent.
            if await AVCaptureDevice.requestAccess(for: .audio), !session.inputs.contains(where: { ($0 as? AVCaptureDeviceInput)?.device.hasMediaType(.audio) == true }), let mic = AVCaptureDevice.default(for: .audio), let i = try? AVCaptureDeviceInput(device: mic), session.canAddInput(i) { session.addInput(i) }
            level(movies)
            movies.startRecording(to: TempFiles.newURL("mov"), recordingDelegate: self)
            recording = true; seconds = 0
            Haptics.tap()
            clock = Task { while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(200)); seconds = movies.recordedDuration.seconds } }
        }
    }
    func endRecording() { if recording { movies.stopRecording() } }
}
extension CameraModel: AVCapturePhotoCaptureDelegate, AVCaptureFileOutputRecordingDelegate {
    nonisolated func photoOutput(_ o: AVCapturePhotoOutput, didFinishProcessingPhoto p: AVCapturePhoto, error: Error?) {
        let i = p.fileDataRepresentation().flatMap { ImageKit.load($0, maxPixelSize: 4096) }, e = error?.localizedDescription
        Task { @MainActor in if let i { self.photo = i } else { self.error = e ?? "The photo could not be taken." } }
    }
    nonisolated func fileOutput(_ o: AVCaptureFileOutput, didFinishRecordingTo url: URL, from: [AVCaptureConnection], error: Error?) {
        let ok = error == nil || (error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool == true, e = error?.localizedDescription
        Task { @MainActor in self.recording = false; self.clock?.cancel(); if ok { self.movie = url } else { self.error = e ?? "The video could not be recorded." } }
    }
}

private struct CameraPreview: UIViewRepresentable {
    let camera: CameraModel
    final class V: UIView { override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self } }
    func makeUIView(context: Context) -> V {
        let v = V()
        if let l = v.layer as? AVCaptureVideoPreviewLayer { l.session = camera.session; l.videoGravity = .resizeAspectFill; camera.layer = l }
        return v
    }
    func updateUIView(_ v: V, context: Context) {}
}

struct CameraScreen: View {
    let ring: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.handoff) private var handoff
    @State private var camera = CameraModel()
    @State private var shape = 0.75
    @State private var light = 0
    @State private var level = 1.0
    @State private var before: Double?
    @State private var pinch: Double?
    @State private var player = LoopPlayer()
    @State private var spot: CGPoint?
    private static let lights: [(name: String, color: RGBA)] = [("White", .white), ("Warm", RGBA(r: 1, g: 0.89, b: 0.72)), ("Peach", RGBA(r: 1, g: 0.80, b: 0.68)), ("Pink", RGBA(r: 1, g: 0.70, b: 0.82)), ("Lilac", RGBA(r: 0.84, g: 0.74, b: 1)), ("Blue", RGBA(r: 0.68, g: 0.84, b: 1)), ("Mint", RGBA(r: 0.70, g: 1, b: 0.86))]

    var body: some View {
        ZStack {
            (ring ? Self.lights[light].color.color : .black).ignoresSafeArea()
            VStack(spacing: 14) {
                HStack {
                    round("xmark", "Close") { dismiss() }
                    Spacer()
                    if camera.recording { Text(String(format: "%d:%02d", Int(camera.seconds) / 60, Int(camera.seconds) % 60)).font(.headline.monospacedDigit()).padding(.horizontal, 12).padding(.vertical, 6).background(.red, in: Capsule()).foregroundStyle(.white) }
                    Spacer()
                    if !ring, !camera.front { round(camera.flash ? "bolt.fill" : "bolt.slash", "Flash") { camera.flash.toggle() } }
                    round("arrow.triangle.2.circlepath.camera", "Switch camera") { camera.flip() }.disabled(camera.recording)
                }.padding(.horizontal)
                Spacer(minLength: 0)
                finder
                Spacer(minLength: 0)
                if ring {
                    HStack(spacing: 10) { ForEach(Self.lights.indices, id: \.self) { i in Button { light = i } label: { Circle().fill(Self.lights[i].color.color).frame(width: 34, height: 34).overlay { Circle().stroke(i == light ? .black : .black.opacity(0.2), lineWidth: i == light ? 3 : 1) } }.accessibilityLabel(Self.lights[i].name) } }
                    HStack { Image(systemName: "sun.min"); Slider(value: $level, in: 0.2...1).tint(.black); Image(systemName: "sun.max") }.foregroundStyle(.black).padding(.horizontal, 40)
                } else if camera.state == .ready {
                    HStack(spacing: 8) { ForEach(camera.front ? [1.0] : (camera.widest < 0.9 ? [camera.widest] : []) + [1.0, 2, 3], id: \.self) { z in Button(z < 1 ? String(format: "%.1f", z) : "\(Int(z))×") { camera.zoom(to: z) }.font(.footnote.weight(.bold)).frame(width: 38, height: 38).background(.white.opacity(abs(camera.zoom - z) < 0.05 ? 0.35 : 0.12), in: Circle()).foregroundStyle(.white) } }
                }
                Picker("Shape", selection: $shape) { Text("3:4").tag(0.75); Text("1:1").tag(1.0); Text("9:16").tag(9.0 / 16) }.pickerStyle(.segmented).frame(width: 220).environment(\.colorScheme, ring ? .light : .dark)
                shutter
                Text("Tap for a photo, hold for a video").font(.caption).foregroundStyle(ring ? .black.opacity(0.6) : .white.opacity(0.6))
            }.padding(.vertical, 8)
            if let p = camera.photo { result(p) } else if let m = camera.movie { result(m) }
        }
        .statusBarHidden()
        .task { await camera.start(front: ring) }
        .onAppear { if ring { before = screen.map { Double($0.brightness) }; screen?.brightness = level }; UIApplication.shared.isIdleTimerDisabled = true }
        .onChange(of: level) { screen?.brightness = level }
        .onDisappear { camera.stop(); player.stop(); if let before { screen?.brightness = before }; UIApplication.shared.isIdleTimerDisabled = false }
        .alert("Camera", isPresented: Binding(get: { camera.error != nil }, set: { if !$0 { camera.error = nil } })) { Button("OK", role: .cancel) {} } message: { Text(camera.error ?? "") }
    }

    private var screen: UIScreen? { (UIApplication.shared.connectedScenes.first { $0.activationState == .foregroundActive } as? UIWindowScene ?? UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen }

    @ViewBuilder private var finder: some View {
        let corner = ring ? 200.0 : 18
        ZStack {
            switch camera.state {
            case .denied:
                VStack(spacing: 12) { Text("PixelCraft can't use the camera").font(.headline); Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.buttonStyle(.borderedProminent) }.foregroundStyle(ring ? .black : .white)
            case .missing: Text("This device has no camera.").foregroundStyle(ring ? .black : .white)
            default:
                CameraPreview(camera: camera)
                    .overlay { if camera.state == .starting { ProgressView().controlSize(.large).tint(ring ? .black : .white) } }
                    .overlay { if let spot { Circle().stroke(.yellow, lineWidth: 1.5).frame(width: 70, height: 70).position(spot).allowsHitTesting(false) } }
                    .gesture(SpatialTapGesture().onEnded { g in camera.focus(g.location); spot = g.location; Task { try? await Task.sleep(for: .seconds(0.8)); spot = nil } })
                    .simultaneousGesture(MagnifyGesture().onChanged { g in let s = pinch ?? camera.zoom; pinch = s; camera.zoom(to: s * g.magnification) }.onEnded { _ in pinch = nil })
            }
        }
        .aspectRatio(shape, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous)).padding(.horizontal, ring ? 56 : 0)
    }

    private var shutter: some View {
        ZStack {
            Circle().stroke(ring ? .black : .white, lineWidth: 4).frame(width: 78, height: 78)
            RoundedRectangle(cornerRadius: camera.recording ? 8 : 34).fill(camera.recording ? .red : ring ? .black : .white).frame(width: camera.recording ? 32 : 64, height: camera.recording ? 32 : 64).animation(.snappy, value: camera.recording)
        }
        .contentShape(Circle())
        .onTapGesture { camera.recording ? camera.endRecording() : camera.shoot() }
        .onLongPressGesture(minimumDuration: 0.4, maximumDistance: 200) { camera.record() } onPressingChanged: { down in if !down, camera.recording { camera.endRecording() } }
        .accessibilityLabel("Take photo").accessibilityAddTraits(.isButton).opacity(camera.state == .ready ? 1 : 0.3).disabled(camera.state != .ready)
    }

    private func round(_ s: String, _ label: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: s).font(.headline).frame(width: 44, height: 44).background((ring ? Color.black : .white).opacity(0.14), in: Circle()) }.foregroundStyle(ring ? .black : .white).accessibilityLabel(label)
    }

    /// The photo cut to the shape that was on screen.
    private func shaped(_ i: CGImage) -> CGImage {
        let w = Double(i.width), h = Double(i.height), a = w > h ? 1 / shape : shape, box = w / h > a ? CGSize(width: h * a, height: h) : CGSize(width: w, height: w / a)
        return i.cropping(to: CGRect(x: (w - box.width) / 2, y: (h - box.height) / 2, width: box.width, height: box.height).integral) ?? i
    }
    private func result(_ raw: CGImage) -> some View {
        let i = shaped(raw)
        return ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 16) {
                ImagePreview(image: i)
                HStack(spacing: 10) {
                    Button { camera.photo = nil } label: { Label("Retake", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                    Button { keep(i); if let handoff { handoff.use(i) } else { app.openEditor(AppModel.project(with: i, name: "Camera")) } } label: { Label(handoff == nil ? "Edit" : "Use", systemImage: handoff == nil ? "slider.horizontal.3" : "checkmark").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                }.controlSize(.large)
                if handoff == nil { Button("Keep it and take another") { keep(i); camera.photo = nil } }
            }.padding().environment(\.colorScheme, .dark)
        }
    }
    private func result(_ url: URL) -> some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 16) {
                LoopView(player: player)
                HStack(spacing: 10) { Button { player.stop(); camera.movie = nil } label: { Label("Retake", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity) }.buttonStyle(.bordered).controlSize(.large) ; MovieActions(url: url, tool: .camera) }
            }.padding().environment(\.colorScheme, .dark)
        }.task(id: url) { if let d = try? await VideoKit.info(url).duration { player.load(url, from: 0, to: d); player.play() } }
    }
    private func keep(_ i: CGImage) {
        Task { await MediaStore.shared.keep(i, tool: ToolID.camera.title) }
        if AppSettings.shared.saveCameraPhotos { Task { do { try await MediaIO.saveImage(i, png: false) } catch { camera.error = error.localizedDescription } } }
    }
}
