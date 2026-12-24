import CoreGraphics
import UIKit

/// A look for words. Applying it keeps the words, their size and their alignment.
nonisolated struct TextStyle: Identifiable, Sendable {
    var name: String
    var spec: TextSpec
    var id: String { name }

    func apply(to old: TextSpec) -> TextSpec {
        var s = spec
        s.text = old.text
        s.fontSize = old.fontSize
        s.alignment = old.alignment
        return s
    }
}

nonisolated enum TextStyles {
    private static func make(_ name: String, _ font: String, _ hex: String, _ more: (inout TextSpec) -> Void = { _ in }) -> TextStyle {
        var s = TextSpec()
        s.fontName = font
        s.color = RGBA(hex: hex) ?? .black
        more(&s)
        return TextStyle(name: name, spec: s)
    }
    private static func c(_ hex: String) -> RGBA { RGBA(hex: hex) ?? .black }
    private static func blend(_ a: String, _ b: String, _ angle: Double = 90) -> GradientFill { GradientFill(colors: [c(a), c(b)], angle: angle) }

    static let all: [TextStyle] = [
        make("Bubble", "ChalkboardSE-Bold", "FF5FA2") { $0.strokeColor = .white; $0.strokeWidth = 0.14 },
        make("Clean", "HelveticaNeue-Bold", "111111"),
        make("Headline", "Futura-CondensedExtraBold", "111111") { $0.allCaps = true },
        make("Neon pink", "AvenirNext-Heavy", "FFFFFF") { $0.glow = c("FF2FA8") },
        make("Neon blue", "AvenirNext-Heavy", "E8FBFF") { $0.glow = c("1FB6FF") },
        make("Sunset", "AvenirNext-Heavy", "FF7A45") { $0.gradient = blend("FFC24B", "FF3D77") },
        make("Ocean", "AvenirNext-Heavy", "2A7BE4") { $0.gradient = blend("43E0E8", "2A49E4") },
        make("Gold", "Didot-Bold", "C99A2E") { $0.gradient = blend("FBE7A1", "B47A17") },
        make("Chrome", "Futura-Bold", "9AA3AE") { $0.gradient = GradientFill(colors: [c("EEF1F5"), c("8A94A3"), c("C6CED9"), c("6C7684")]) },
        make("Comic", "ChalkboardSE-Bold", "FFE14A") { $0.strokeColor = .black; $0.strokeWidth = 0.1; $0.allCaps = true },
        make("Sticker", "AvenirNext-Heavy", "FF4B3E") { $0.strokeColor = .white; $0.strokeWidth = 0.16 },
        make("Label", "AvenirNext-Bold", "FFFFFF") { $0.background = c("111111") },
        make("Tag", "AvenirNext-Bold", "111111") { $0.background = c("FFE14A") },
        make("Pill", "AvenirNext-DemiBold", "FFFFFF") { $0.background = c("5B5BF0") },
        make("Elegant", "Didot", "1C1C1C") { $0.letterSpacing = 0.06 },
        make("Script", "SnellRoundhand-Black", "1C1C1C"),
        make("Handwritten", "BradleyHandITCTT-Bold", "24324A"),
        make("Marker", "MarkerFelt-Wide", "1C1C1C"),
        make("Typewriter", "AmericanTypewriter-Bold", "2B2B2B"),
        make("Chalk", "Chalkduster", "FFFFFF"),
        make("Wide", "AvenirNext-DemiBold", "111111") { $0.allCaps = true; $0.letterSpacing = 0.28 },
        make("Classic", "Baskerville-Bold", "2C1D12"),
        make("Berry", "Futura-Bold", "8B2BE2") { $0.gradient = blend("FF5FD0", "6B2BE2", 0) },
        make("Fresh", "AvenirNext-Heavy", "27A567") { $0.gradient = blend("B8F25A", "12A36B") },
        make("Outline", "AvenirNext-Heavy", "FFFFFF") { $0.strokeColor = .black; $0.strokeWidth = 0.05 },
        make("Retro", "Copperplate-Bold", "E4572E") { $0.strokeColor = c("FFF3D6"); $0.strokeWidth = 0.1 },
        make("Mono", "Menlo-Bold", "111111"),
        make("Terminal", "Menlo-Bold", "39FF88") { $0.glow = c("0BBF5B") },
        make("Candy", "ChalkboardSE-Bold", "FF7AC6") { $0.gradient = GradientFill(colors: [c("FF7AC6"), c("FFD36B"), c("7ADBFF")], angle: 0); $0.strokeColor = .white; $0.strokeWidth = 0.1 },
        make("Poster", "Impact", "D7263D") { $0.allCaps = true },
    ]

    /// Fonts that suit designs, first in the font list.
    static let fonts: [String] = ["HelveticaNeue-Bold", "Poppins-SemiBold", "Poppins-Black", "Poppins-Light", "BebasNeue-Regular", "Anton-Regular", "ArchivoBlack-Regular", "DMSerifDisplay-Regular", "DMSerifDisplay-Italic", "AbrilFatface-Regular", "YesevaOne-Regular", "Italiana-Regular",
                                  "Lobster-Regular", "Pacifico-Regular", "GreatVibes-Regular", "Sacramento-Regular", "PermanentMarker-Regular", "Shrikhand-Regular", "Bangers-Regular", "LilitaOne-Regular", "Righteous-Regular", "AlfaSlabOne-Regular", "Bungee-Regular", "RubikMonoOne-Regular", "Limelight-Regular", "SpecialElite-Regular", "Audiowide-Regular", "Monoton-Regular", "VT323-Regular", "PressStart2P-Regular",
                                  "AvenirNext-Heavy", "AvenirNext-DemiBold", "AvenirNext-Regular", "Futura-CondensedExtraBold", "Futura-Bold", "Futura-Medium", "Didot-Bold", "Didot", "Georgia-Bold",
                                  "Baskerville-Bold", "Baskerville-SemiBoldItalic", "Impact", "GillSans-Bold", "GillSans-Light", "Optima-ExtraBlack", "Rockwell-Bold", "AmericanTypewriter-Bold", "Copperplate-Bold", "Cochin-BoldItalic",
                                  "Palatino-Bold", "HoeflerText-BlackItalic", "BodoniSvtyTwoITCTT-Bold", "SnellRoundhand-Black", "Zapfino", "SavoyeLetPlain", "BradleyHandITCTT-Bold", "Noteworthy-Bold", "MarkerFelt-Wide",
                                  "ChalkboardSE-Bold", "Chalkduster", "PartyLetPlain", "Papyrus", "Menlo-Bold", "CourierNewPS-BoldMT", "DINCondensed-Bold", "DINAlternate-Bold", "TrebuchetMS-Bold", "Verdana-Bold", "ArialRoundedMTBold"]
        .filter { UIFont(name: $0, size: 12) != nil }
    /// Every other font on the device, one style per family.
    static let more: [String] = {
        let have = Set(fonts.compactMap { UIFont(name: $0, size: 12)?.familyName })
        return UIFont.familyNames.sorted().filter { !have.contains($0) }.compactMap { UIFont.fontNames(forFamilyName: $0).first { $0.contains("Bold") } ?? UIFont.fontNames(forFamilyName: $0).first }
    }()
}
