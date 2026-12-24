import SwiftUI

/// Texts for shops and feeds, written on the device by Apple's language model.
struct WriterScreen: View {
    nonisolated struct Kind: Identifiable, Hashable, Sendable {
        var name: String, symbol: String, ask: String
        var id: String { name }
        static let all = [
            Kind(name: "Product description", symbol: "shippingbox", ask: "Write a product description for an online shop: two short paragraphs, then up to four bullet points with facts."),
            Kind(name: "Listing title", symbol: "tag", ask: "Write five listing titles for a marketplace, one per line, at most 80 characters each, with the words buyers search for first."),
            Kind(name: "Instagram caption", symbol: "camera", ask: "Write three different Instagram captions, separated by blank lines, each with a strong first line and three to five fitting hashtags."),
            Kind(name: "Advert", symbol: "megaphone", ask: "Write three short adverts, separated by blank lines. Each has a headline of at most 30 characters and one line of at most 90 characters."),
            Kind(name: "Video script", symbol: "video", ask: "Write a spoken script for a 20-second vertical video: a hook, the benefit, and what to do next. Only the words to say, about 50 words."),
            Kind(name: "Email", symbol: "envelope", ask: "Write a short marketing email with a subject line and at most 120 words."),
            Kind(name: "Sale announcement", symbol: "percent", ask: "Write a sale announcement in three lengths: one line, two sentences, and a short paragraph."),
            Kind(name: "Reply to a review", symbol: "star.bubble", ask: "Write a polite, specific reply to this customer review, at most 80 words. Offer help when the customer is unhappy."),
            Kind(name: "Brand names", symbol: "seal", ask: "Suggest ten brand names, one per line, each with a few words on why it fits."),
        ]
    }
    @State private var kind = Kind.all[0]
    @State private var about = ""
    @State private var tone: String? = "Friendly"
    @State private var language = Locale.current.localizedString(forLanguageCode: Locale.current.language.languageCode?.identifier ?? "en") ?? "English"
    @State private var text = ""
    @State private var busy: String?
    @State private var error: String?
    @State private var copied = false
    @FocusState private var typing: Bool

    var body: some View {
        ToolScreen(tool: .magicWriter, busy: busy, error: $error) {
            Form {
                if !Writer.isAvailable { Label(Writer.unavailableMessage, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.secondary) }
                Section {
                    Picker("Write a", selection: $kind) { ForEach(Kind.all) { Label($0.name, systemImage: $0.symbol).tag($0) } }
                    TextField("What is it about? Name, material, size, who it is for", text: $about, axis: .vertical).lineLimit(3...8).focused($typing)
                    ChipRow(items: ["Friendly", "Professional", "Playful", "Luxury", "Direct"], title: { $0 }, selection: $tone).listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                    TextField("Language", text: $language)
                }
                Section { Button { write() } label: { Text(text.isEmpty ? "Write" : "Write again").frame(maxWidth: .infinity) }.disabled(about.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !Writer.isAvailable) }
                if !text.isEmpty {
                    Section("Text") {
                        TextField("Text", text: $text, axis: .vertical).focused($typing)
                        HStack {
                            Button { UIPasteboard.general.string = text; copied = true; Haptics.success() } label: { Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") }
                            Spacer()
                            ShareLink(item: text)
                        }.buttonStyle(.borderless)
                    }
                    Section("Change it") { ForEach(["Shorter", "Longer", "Simpler words", "More persuasive"], id: \.self) { c in Button(c) { write(change: c) } } }
                }
            }.scrollDismissesKeyboard(.interactively)
        }
        .onChange(of: text) { copied = false }
    }

    private func write(change: String? = nil) {
        typing = false
        busy = "Writing"
        let rules = "You write marketing text for small shops. Use only the facts you are given; never invent prices, materials, awards or claims. Plain text without markdown. Tone: \(tone ?? "neutral"). Language: \(language)."
        let ask = change.map { "Rewrite this text. Change: \($0). Keep the facts.\n\n\(text)" } ?? "\(kind.ask)\n\nAbout: \(about)"
        Task { defer { busy = nil }; do { text = try await Writer.write(instructions: rules, prompt: ask) } catch { self.error = error.localizedDescription } }
    }
}
