import PhotosUI
import SwiftUI

/// Set when a tool was opened from a design: the picture to start with, and where the result goes.
struct ToolHandoff {
    var image: CGImage
    var use: (CGImage) -> Void
}
extension EnvironmentValues { @Entry var handoff: ToolHandoff? = nil }

// MARK: - Tool scaffold

/// Full-screen tool chrome: title, close button, error alert and a busy overlay.
struct ToolScreen<Content: View, Trailing: View>: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    var tool: ToolID
    var busy: String? = nil
    @Binding var error: String?
    /// Built right away, not later on: a screen only redraws for the state it reads while its own body runs.
    let content: Content, trailing: Trailing

    init(tool: ToolID, busy: String? = nil, error: Binding<String?>, @ViewBuilder content: () -> Content,
         @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.tool = tool
        self.busy = busy
        self._error = error
        self.content = content()
        self.trailing = trailing()
    }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay { if let busy { BusyOverlay(label: busy) } }
                .navigationTitle(tool.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { dismiss() } label: { Image(systemName: "xmark") }
                            .accessibilityLabel("Close")
                    }
                    ToolbarItem(placement: .topBarTrailing) { trailing }
                }
                .alert("Something went wrong", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                    Button("OK", role: .cancel) { error = nil }
                    if error?.contains("Settings ▸ AI") == true {
                        Button("Add key") { error = nil; app.showKeySheet = true }
                    }
                } message: { Text(error ?? "") }
        }
    }
}

struct BusyOverlay: View {
    var label: String
    var body: some View {
        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView().controlSize(.large)
                Text(label).font(.callout.weight(.medium)).multilineTextAlignment(.center)
            }
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(40)
        }
        .transition(.opacity)
    }
}

// MARK: - Picking photos

/// Big empty-state button that picks one photo.
struct PhotoDropZone: View {
    var title = "Choose a photo"
    var subtitle: String? = nil
    var symbol = "photo.on.rectangle.angled"
    var maxPixelSize = 2400
    var onPick: (CGImage) -> Void
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) {
            VStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 44, weight: .light))
                Text(title).font(.headline)
                if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center) }
            }
            .frame(maxWidth: .infinity, minHeight: 220)
            .padding()
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [7, 6])).foregroundStyle(.tertiary))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onChange(of: item) { _, new in
            guard let new else { return }
            Task {
                if let img = await MediaIO.loadImage(new, maxPixelSize: maxPixelSize) { onPick(img) }
                item = nil
            }
        }
        .onAppear { if let i = Check.photo() { onPick(i) } }
        Button("Try it with a sample picture") { Task { if let i = await backgroundValue({ Sample.picture() }) { onPick(i) } } }.font(.subheadline).padding(.top, 4)
    }
}

/// Small button that picks one photo.
struct PhotoPickButton<Label: View>: View {
    var maxPixelSize = 2400
    var onPick: (CGImage) -> Void
    @ViewBuilder var label: () -> Label
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) { label() }
            .onChange(of: item) { _, new in
                guard let new else { return }
                Task {
                    if let img = await MediaIO.loadImage(new, maxPixelSize: maxPixelSize) { onPick(img) }
                    item = nil
                }
            }
    }
}

/// Square thumbnail slot for an input image ("Garment", "Model", "End frame").
struct ImageSlot: View {
    var title: String
    var image: CGImage?
    var onPick: (CGImage) -> Void
    var onClear: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 6) {
            PhotoPickButton(onPick: onPick) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground))
                    if let image {
                        Image(decorative: image, scale: 1).resizable().scaledToFit().padding(4)
                    } else {
                        Image(systemName: "plus").font(.title2).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 96, height: 96)
            }
            .buttonStyle(.plain)
            .overlay(alignment: .topTrailing) {
                if image != nil, let onClear {
                    Button(action: onClear) { Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.6)) }
                        .offset(x: 6, y: -6)
                }
            }
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Results

/// Save / Share / Edit actions for a finished image. Adds the result to the media library once.
struct ResultActions: View {
    @Environment(AppModel.self) private var app
    @Environment(\.handoff) private var handoff
    var image: CGImage
    var tool: ToolID
    var prompt: String? = nil
    var editPanel: EditorPanel? = nil
    @State private var saved = false
    @State private var error: String?
    /// What the library holds of this result.
    @State private var kept: MediaItem?
    @State private var filed: ObjectIdentifier?

    var body: some View {
        HStack(spacing: 10) {
            Button {
                Task {
                    do { try await MediaIO.saveImage(image, png: ImageKit.isCutout(image)); saved = true; Haptics.success() }
                    catch { self.error = error.localizedDescription }
                }
            } label: { Label(saved ? "Saved" : "Save", systemImage: saved ? "checkmark" : "arrow.down.to.line") }
                .buttonStyle(.bordered)
            if let share = ShareableImage(image, png: ImageKit.isCutout(image)) {
                ShareLink(item: share, preview: SharePreview("PixelCraft", image: Image(decorative: image, scale: 1))) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
            }
            if let handoff {
                Button { handoff.use(image) } label: { Label("Use", systemImage: "checkmark") }.buttonStyle(.borderedProminent)
            } else {
                Button { app.openEditor(AppModel.project(with: image, name: tool.title, panel: editPanel)) } label: { Label("Edit", systemImage: "slider.horizontal.3") }
                    .buttonStyle(.borderedProminent)
            }
        }
        .controlSize(.large)
        // Sliders and brushes make many versions. The library keeps the one that stays, in place of the one before.
        .task(id: ObjectIdentifier(image)) {
            saved = false
            try? await Task.sleep(for: .seconds(1.2))
            if !Task.isCancelled { await file() }
        }
        .onDisappear { if filed != ObjectIdentifier(image) { Task { await file() } } }
        .alert("Couldn't save", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(error ?? "") }
    }

    private func file() async {
        filed = ObjectIdentifier(image)
        let old = kept
        kept = await MediaStore.shared.keep(image, tool: tool.title, prompt: prompt)
        if let old, kept != nil { MediaStore.shared.delete(old) }
    }
}

/// Before/after comparison with a draggable divider.
struct CompareView: View {
    var before: CGImage
    var after: CGImage
    @State private var split = 0.5

    var body: some View {
        GeometryReader { geo in
            let fit = fitted(CGSize(width: after.width, height: after.height), in: geo.size)
            ZStack(alignment: .topLeading) {
                Checkerboard()
                Image(decorative: before, scale: 1).resizable().interpolation(.high)
                Image(decorative: after, scale: 1).resizable().interpolation(.high)
                    .mask(alignment: .leading) { Rectangle().frame(width: fit.width * split) }
                Rectangle().fill(.white).frame(width: 2).offset(x: fit.width * split - 1)
                    .shadow(radius: 2)
                Circle().fill(.white).frame(width: 30, height: 30).shadow(radius: 3)
                    .overlay(Image(systemName: "arrow.left.and.right").font(.caption.bold()).foregroundStyle(.black))
                    .offset(x: fit.width * split - 15, y: fit.height / 2 - 15)
            }
            .frame(width: fit.width, height: fit.height)
            .overlay(alignment: .top) {
                // The new picture is on the left of the divider.
                HStack { CornerLabel("After"); Spacer(minLength: 4); CornerLabel("Before") }.padding(8).allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { split = min(max($0.location.x / fit.width, 0), 1) })
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }
}

/// A type of its own: inside a view, a function called `tag` would be SwiftUI's, and put the view into itself.
private struct CornerLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.caption2.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 9).padding(.vertical, 5).background(.black.opacity(0.45), in: Capsule()) }
}

func fitted(_ size: CGSize, in box: CGSize) -> CGSize {
    guard size.width > 0, size.height > 0 else { return box }
    let s = min(box.width / size.width, box.height / size.height)
    return CGSize(width: size.width * s, height: size.height * s)
}

/// Shows a CGImage fitted, over a checkerboard when it has transparency.
struct ImagePreview: View {
    var image: CGImage
    var body: some View {
        GeometryReader { geo in
            let fit = fitted(CGSize(width: image.width, height: image.height), in: geo.size)
            ZStack {
                if ImageKit.hasAlpha(image) { Checkerboard() }
                Image(decorative: image, scale: 1).resizable().interpolation(.high)
            }
            .frame(width: fit.width, height: fit.height)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }
}

// MARK: - Cloud gate

/// Shown instead of a cloud tool's controls until a fal.ai key is added.
struct CloudKeyCard: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "key.icloud").font(.system(size: 38))
            Text("Connect fal.ai").font(.headline)
            Text("This tool runs on hosted AI models. Add your fal.ai API key once and every cloud tool works. Your photos are sent to fal.ai only when you run a cloud tool.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Add API key") { app.showKeySheet = true }.buttonStyle(.borderedProminent)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding()
    }
}

struct KeyEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var key = AppSettings.shared.falKey
    @State private var checking = false
    @State private var result: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("fal.ai API key", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(.body, design: .monospaced))
                } footer: {
                    Text("Create a key at fal.ai ▸ Dashboard ▸ Keys. It's stored in this device's Keychain. Cloud tools are billed to your fal.ai account.")
                }
                Section {
                    Button {
                        AppSettings.shared.falKey = key
                        checking = true
                        result = nil
                        Task {
                            do { try await FalClient(key: key.trimmingCharacters(in: .whitespaces)).verifyKey(); result = "Key works." }
                            catch { result = error.localizedDescription }
                            checking = false
                        }
                    } label: { HStack { Text("Save and test"); if checking { Spacer(); ProgressView() } } }
                    .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty || checking)
                    if let result { Text(result).font(.footnote).foregroundStyle(result == "Key works." ? .green : .red) }
                }
            }
            .navigationTitle("Cloud AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { AppSettings.shared.falKey = key; dismiss() }
                }
            }
        }
    }
}

// MARK: - Inputs

struct PromptBar: View {
    @Binding var text: String
    var placeholder: String
    var buttonTitle = "Generate"
    var disabled = false
    var onSubmit: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(placeholder, text: $text, axis: .vertical)
                .lineLimit(1...4)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .submitLabel(.go)
                .onSubmit { if !disabled { onSubmit() } }
            Button(action: onSubmit) {
                Image(systemName: "arrow.up").font(.headline).frame(width: 40, height: 40)
            }
            .buttonStyle(.borderedProminent)
            .clipShape(Circle())
            .disabled(disabled || text.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityLabel(buttonTitle)
        }
    }
}

/// Horizontal chips for presets.
struct ChipRow<Item: Hashable>: View {
    var items: [Item]
    var title: (Item) -> String
    @Binding var selection: Item?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.self) { item in
                    let on = selection == item
                    Button(title(item)) { selection = on ? nil : item }
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(on ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule())
                        .foregroundStyle(on ? .white : .primary)
                }
            }
            .padding(.horizontal)
        }
    }
}

struct LabeledSlider: View {
    var title: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var format: (Double) -> String = { String(format: "%.0f", $0 * 100) }
    var onEditingChanged: (Bool) -> Void = { _ in }

    var body: some View {
        HStack(spacing: 10) {
            Text(title).font(.subheadline).frame(width: 92, alignment: .leading)
            Slider(value: $value, in: range, onEditingChanged: onEditingChanged)
            Text(format(value)).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 40, alignment: .trailing)
        }
    }
}
