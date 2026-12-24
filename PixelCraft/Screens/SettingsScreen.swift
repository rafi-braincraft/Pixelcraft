import PhotosUI
import SwiftUI

struct SettingsScreen: View {
    @Environment(AppModel.self) private var app
    @State private var settings = AppSettings.shared
    @State private var store = ProjectStore.shared
    @State private var used: Int64?
    @State private var freed = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { app.showKeySheet = true } label: { LabeledContent { Text(settings.hasCloudKey ? "Added" : "Not added") } label: { Label("fal.ai API key", systemImage: "key") } }.tint(.primary)
                    NavigationLink { ModelsScreen() } label: { Label("Models", systemImage: "cpu") }
                } header: { Text("Cloud AI") } footer: { Text("Optional. Cutouts, shadows, erasing, filters, upscaling, writing and every video tool except the presenter work on this device without it. Photos go to fal.ai only when you run a cloud tool, and fal.ai bills your own account.") }
                Section("Your brand") { NavigationLink { BrandScreen() } label: { Label("Brand kit", systemImage: "seal") } }
                Section("Export") {
                    Picker("Format", selection: $settings.exportFormat) { ForEach(AppSettings.ExportFormat.allCases) { Text($0.rawValue).tag($0) } }
                    Picker("Size", selection: $settings.exportScale) { ForEach([1.0, 2, 3], id: \.self) { Text("\(Int($0))×").tag($0) } }
                    MovieFormatPicker()
                    LabeledContent("File name") { TextField("PixelCraft", text: $settings.filenamePrefix).multilineTextAlignment(.trailing) }
                }
                Section("App") {
                    Picker("Appearance", selection: $settings.appearance) { ForEach(AppSettings.Appearance.allCases) { Text($0.rawValue).tag($0) } }
                    IconRow()
                    Toggle("Save camera photos to Photos", isOn: $settings.saveCameraPhotos)
                    if !settings.dismissedPinSuggestions.isEmpty { Button("Suggest tools to pin again") { settings.resetTips(); Haptics.success() } }
                }
                Section {
                    LabeledContent("Used by PixelCraft") { if let used { Text(ByteCountFormatter.string(fromByteCount: used, countStyle: .file)) } else { ProgressView() } }
                    Button(freed ? "Done" : "Free up space") { store.freeUpSpace(); measure(); freed = true; Haptics.success() }.disabled(freed)
                    NavigationLink { TrashScreen() } label: { LabeledContent("Recently deleted") { Text("\(store.trashedProjects.count)") } }
                } header: { Text("Storage") } footer: { Text("Freeing space removes temporary files and pictures no design uses. Your designs stay.") }
                Section("Privacy") { Text("PixelCraft has no accounts, ads or tracking. Designs stay on this device. Your API key is kept in the Keychain.").font(.footnote).foregroundStyle(.secondary) }
                Section { NavigationLink("Font licences") { FontLicences() } }
            }
            .navigationTitle("Settings").scrollDismissesKeyboard(.interactively)
            .task { measure() }
        }
    }
    private func measure() { Task { used = store.storageUsed() } }
}

/// The licences of the fonts that come with the app, which have to be shipped along.
private struct FontLicences: View {
    @State private var parts: [String] = []
    var body: some View {
        ScrollView { LazyVStack(alignment: .leading, spacing: 10) { ForEach(parts.indices, id: \.self) { Text(parts[$0]).font(.caption2.monospaced()).frame(maxWidth: .infinity, alignment: .leading) } }.padding() }
            .navigationTitle("Font licences").navigationBarTitleDisplayMode(.inline)
            .task { if let u = Bundle.main.url(forResource: "FontLicenses", withExtension: "txt") { parts = await backgroundValue { ((try? String(contentsOf: u, encoding: .utf8)) ?? "").components(separatedBy: "\n\n").filter { !$0.isEmpty } } } }
    }
}

/// The icon on the Home Screen.
private struct IconRow: View {
    @State private var now = UIApplication.shared.alternateIconName ?? "AppIcon"
    @State private var error: String?
    private static let icons = [("AppIcon", "Violet"), ("IconNight", "Night"), ("IconPaper", "Paper"), ("IconMint", "Mint")]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("App icon")
            HStack(spacing: 14) {
                ForEach(Self.icons, id: \.0) { name, title in
                    Button {
                        Task { do { try await UIApplication.shared.setAlternateIconName(name == "AppIcon" ? nil : name); now = name } catch { self.error = error.localizedDescription } }
                    } label: {
                        VStack(spacing: 5) {
                            Image(name + "Preview").resizable().frame(width: 54, height: 54).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(now == name ? Color.accentColor : .clear, lineWidth: 2.5).padding(-4) }
                            Text(title).font(.caption2).foregroundStyle(now == name ? Color.accentColor : .secondary)
                        }
                    }.buttonStyle(.plain).accessibilityAddTraits(now == name ? .isSelected : [])
                }
            }.padding(.horizontal, 4)
            if let error { Text(error).font(.footnote).foregroundStyle(.red) }
        }.padding(.vertical, 4)
    }
}

private struct ModelsScreen: View {
    @State private var settings = AppSettings.shared
    var body: some View {
        Form {
            Section { } footer: { Text("Each tool uses one model on fal.ai. You can put in another model's id if it takes the same inputs. Leave a field empty for the default.") }
            ForEach(AIModel.allCases) { m in
                Section(m.title) { TextField(m.defaultID, text: Binding(get: { settings.modelOverrides[m.rawValue] ?? "" }, set: { settings.modelOverrides[m.rawValue] = $0.isEmpty ? nil : $0 })).font(.system(.footnote, design: .monospaced)).textInputAutocapitalization(.never).autocorrectionDisabled() }
            }
        }.navigationTitle("Models").navigationBarTitleDisplayMode(.inline)
    }
}

struct BrandScreen: View {
    @State private var brand = BrandKit.shared
    @State private var color = Color.blue
    @State private var fonts = false
    var body: some View {
        Form {
            Section {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 12)], spacing: 12) {
                    ForEach(brand.colors, id: \.self) { c in VStack(spacing: 4) { Circle().fill(c.color).frame(width: 44, height: 44).overlay { Circle().stroke(.gray.opacity(0.3)) }; Text(c.hex).font(.system(size: 9, design: .monospaced)) }.contextMenu { Button(role: .destructive) { brand.colors.removeAll { $0 == c } } label: { Label("Remove", systemImage: "trash") } } }
                }.padding(.vertical, brand.colors.isEmpty ? 0 : 6)
                HStack { ColorPicker("New colour", selection: $color, supportsOpacity: false); Button("Add") { let c = RGBA(color); if !brand.colors.contains(c) { brand.colors.append(c) } }.buttonStyle(.bordered) }
            } header: { Text("Colours") } footer: { Text("They come first in every colour row. Hold one to remove it.") }
            Section("Fonts") {
                ForEach(brand.fonts, id: \.self) { f in Text(UIFont(name: f, size: 12)?.familyName ?? f).font(.custom(f, fixedSize: 19)) }.onDelete { brand.fonts.remove(atOffsets: $0) }
                Button("Add a font") { fonts = true }
            }
            Section("Logos") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        PhotoPickButton(onPick: { brand.addLogo($0) }) { Image(systemName: "plus").font(.title3).frame(width: 76, height: 76).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12)) }.accessibilityLabel("Add a logo")
                        ForEach(brand.logos, id: \.self) { l in FileThumb(url: AssetStore.url(l)).frame(width: 76, height: 76).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12)).contextMenu { Button(role: .destructive) { brand.logos.removeAll { $0 == l } } label: { Label("Remove", systemImage: "trash") } } }
                    }.padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Brand kit").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $fonts) {
            NavigationStack {
                List((TextStyles.fonts + TextStyles.more).filter { !brand.fonts.contains($0) }, id: \.self) { f in Button { brand.fonts.append(f); fonts = false } label: { Text(UIFont(name: f, size: 12)?.familyName ?? f).font(.custom(f, fixedSize: 20)) }.tint(.primary) }
                    .navigationTitle("Fonts").navigationBarTitleDisplayMode(.inline).toolbar { Button("Cancel") { fonts = false } }
            }
        }
    }
}
