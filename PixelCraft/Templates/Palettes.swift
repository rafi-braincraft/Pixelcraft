import CoreGraphics
import UIKit

nonisolated extension RGBA {
    /// How well two colours can be told apart, 1...21, as in the accessibility guidelines.
    func contrast(_ o: RGBA) -> Double {
        func lin(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        func lum(_ c: RGBA) -> Double { 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b) }
        let x = lum(self), y = lum(o)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
    func far(_ o: RGBA) -> Double { let x = r - o.r, y = g - o.g, z = b - o.b; return (x * x + y * y + z * z).squareRoot() }
    func faded(_ alpha: Double) -> RGBA { var c = self; c.a = alpha; return c }
}

/// Five colours that go together: the ground, what is written on it, the strong colour, what is written on that, and a quiet second ground.
nonisolated struct Palette: Hashable, Sendable {
    var paper: RGBA
    var ink: RGBA
    var pop: RGBA
    var on: RGBA
    var soft: RGBA

    init(_ s: String) {
        let c = s.split(separator: " ").map { RGBA(hex: String($0)) ?? .black }
        paper = c[0]; ink = c[1]; pop = c[2]; on = c[3]; soft = c[4]
    }
}

/// The fonts of a design.
nonisolated struct Look: Hashable, Sendable {
    var head: String
    var body: String
    var strong: String
    var script: String
    var caps: Bool
    var track: Double

    init(_ s: String) {
        let w = s.split(separator: " ").map(String.init)
        head = w[0]; body = w[1]; strong = w[2]; script = w[3]; caps = w.contains("caps"); track = w.count > 5 ? Double(w[5]) ?? 0 : 0
    }
}

nonisolated enum Mood: String, CaseIterable, Sendable {
    case clean, bold, elegant, luxe, playful, natural, retro, tech
    case xmas, halloween, valentine, easter, eid, lunar, diwali, stpat, autumn, summer, winter, newyear

    var palettes: [Palette] { Self.colours[self] ?? Self.colours[.clean]! }
    var looks: [Look] { Self.fonts[self] ?? Self.fonts[Self.voice[self] ?? .clean]! }
    /// Which everyday mood lends a holiday its fonts.
    private static let voice: [Mood: Mood] = [.xmas: .retro, .halloween: .playful, .valentine: .elegant, .easter: .playful, .eid: .luxe, .lunar: .luxe, .diwali: .luxe, .stpat: .retro, .autumn: .natural, .summer: .playful, .winter: .clean, .newyear: .luxe]

    private static func make(_ s: String) -> [Palette] { s.split(separator: "\n").map { Palette(String($0)) } }
    private static func type(_ s: String) -> [Look] { s.split(separator: "\n").map { Look(String($0)) } }

    /// ground, writing, strong, on strong, quiet
    private static let colours: [Mood: [Palette]] = [
        .clean: make("""
        FFFFFF 15161A 2F5BFF FFFFFF E9EEFF
        F6F6F3 17181B E33F1B FFFFFF FFE3D9
        F3F1EC 23201C 0F7B6C FFFFFF D9E8E2
        FFFFFF 111111 111111 FFFFFF ECECEC
        EEF2F6 14213D FCA311 14213D D5DEE9
        F7F7FB 1F1B3A 6C4DF6 FFFFFF E3DDFD
        F4F7F2 1D2A22 25804B FFFFFF D7EBDC
        FFF8F0 2A1F1A CB3F50 FFFFFF F8DDD6
        F2F6FA 0F2A43 0B7FAB FFFFFF D3E6F0
        """),
        .bold: make("""
        FFD21F 111111 111111 FFD21F FFE67A
        D92B14 FFFFFF FFE14A 1A1A1A F0553D
        1433FF FFFFFF FFE600 0A0A0A 3D58FF
        FF6FA3 1D0714 1D0714 FFFFFF FF9DC0
        0B0B0D FFFFFF D7FF3E 0B0B0D 26262B
        00A878 062019 FFF05A 062019 4CCBA6
        6A1FD0 FFFFFF FFCB2E 1B0838 8A49E3
        FF7A00 1A0D00 1A0D00 FFFFFF FFA24D
        111111 FFFFFF FF4A3D 111111 2C2C2C
        C8F135 10130A 10130A C8F135 E0F884
        F4F4F4 0D0D0D FF3D1F 0D0D0D FFD9D1
        """),
        .elegant: make("""
        F5EFE6 2B211A 8A5A3B FFFFFF E6D8C6
        F3E9E4 3A2328 9C4A55 FFFFFF E7CFCB
        1F1B18 F3E9DC C9A26B 1F1B18 38302A
        EDEBE4 1E2A26 3C5A4C FFFFFF D3D8CC
        FBF7F2 191714 191714 FBF7F2 E9E0D4
        20262E EFE9DF D8B47E 20262E 35404D
        F6E7E1 4A1E2A A8475E FFFFFF EBCBC3
        E9E4F0 2C2240 6B4E9B FFFFFF D3C8E4
        DDE3E8 1F2A36 35506B FFFFFF C4CFD9
        """),
        .luxe: make("""
        0E0E10 F4EBDA D4AF6A 0E0E10 26241F
        12231D F2EADB C8A45C 12231D 21402F
        2A0F16 F7E9E1 D9A86C 2A0F16 47202B
        10182B F0EBE0 C9A96A 10182B 1F2C49
        F4EEE3 1A1613 96702F FFFFFF E3D6BF
        1B1426 F3ECF7 CDB4F0 1B1426 33284A
        """),
        .playful: make("""
        FFE3EC 4A1532 D9316B FFFFFF FFC4D8
        E0F4FF 11324D 1877CC FFFFFF BDE3FB
        FFF3C4 3D2B00 FF8A00 2A1800 FFE389
        E3F8E5 14361F 1F8A3E FFFFFF C3ECC9
        F0E6FF 2E1A52 8143E6 FFFFFF DCC8FB
        FFEDDF 47200F D94F1B FFFFFF FFD2B5
        DFF7F3 0E3B37 0C857A FFFFFF B7EAE2
        FFD9E8 2B1055 5B2BE0 FFFFFF FFB8D4
        FFFBEA 2B2350 F25C54 2B1230 C9E4FF
        """),
        .natural: make("""
        F2EFE4 2C3325 5C7346 FFFFFF DCDDC5
        E8DCC8 3B2A1A A4572B FFFFFF D4BF9F
        DDE5D6 1F3022 3F6B45 FFFFFF C0CFB6
        F7EBDD 3A2618 B45C2A FFFFFF EBCFB2
        2D3A2E F1EDDE C7D08A 2D3A2E 445643
        E3D5C2 2A2019 7B4A2D FFFFFF CDB79B
        EAF0E4 23392F D07A3C 1D1207 CBDCC3
        """),
        .retro: make("""
        F4E3C1 3B1F1A C73F23 FFFFFF F2B544
        2E4A62 F7E7C6 F2A541 2E1F14 43698A
        F6D6A8 2F2A4A CF4322 FFFFFF 3FA7A0
        A9321B FFF1D0 F6C445 3A140A C95236
        FFE8B8 4B2E1E 17746D FFFFFF F5A65B
        3D2C5E FFE9C9 FF8A5B 2B1B3D 5F478A
        E9D8A6 23303A 9B2226 FFF6E0 94D2BD
        """),
        .tech: make("""
        0A0F1E E9F1FF 3DDCFF 06121C 1B2745
        0D0B1A F3EEFF 9B6BFF 0D0B1A 261F47
        07130F E3FFF2 2BF5A0 07130F 14302A
        F2F5F9 0F172A 2563EB FFFFFF DBE6F7
        140A1F FFEAFB FF4FD8 140A1F 321A48
        101114 F5F6F8 FF6A3D 101114 282A31
        """),
        .xmas: make("""
        9E1B22 FFF6E9 F2C14E 3A0A0C B93A40
        0F3D2E FFF4E0 E0B04C 0F3D2E 1F5A45
        F7F1E6 20352A B3262E FFFFFF E3DCC8
        """),
        .halloween: make("""
        160F1F FFE9CF FF7A1A 160F1F 33234A
        FF8A1F 1B0E05 1B0E05 FF9A3D FFB066
        2A1240 F7E8FF A6E22E 1A0A29 48276A
        """),
        .valentine: make("""
        FFE1E6 4F0F20 C81E42 FFFFFF FFC2CC
        8E1230 FFE9EC FFB3C1 4F0A1B AD3350
        FFF1EC 5A1A24 D6455D FFFFFF FFD3CC
        """),
        .easter: make("""
        FFF6D6 3F3560 7457CB FFFFFF FFDDEA
        DDF3EA 23453A C94468 FFFFFF FBE7A8
        F1E6FF 3A2A5C 2E8B6F FFFFFF FFE9A8
        """),
        .eid: make("""
        0D3B3A F8EFD8 E2B857 0D3B3A 1C5957
        1B1F4A F6ECD3 E6BE6A 1B1F4A 323780
        F5EEDC 14403A 9A7424 FFFFFF DCE5D3
        """),
        .lunar: make("""
        B0161B FFEBC2 F7C548 5A0508 C93A2E
        FFF0D9 7A0E12 C2211F FFFFFF FFD79A
        5E0A12 FFE6BD EDB84B 4A060C 83202A
        """),
        .diwali: make("""
        4A1052 FFE9BF FFB52E 3A0A40 6D2B77
        7A1B12 FFEBC9 FFC23C 4A0D07 9A3825
        1D1147 FFEED2 FF9F45 1D1147 3A2A78
        """),
        .stpat: make("""
        0F5C35 F5FAE6 F4C542 0A3B22 1F7D4F
        EEF6E2 123F27 1B7A43 FFFFFF CFE6BE
        F4C542 0A3B22 0A3B22 F4F8E4 FFE08A
        """),
        .autumn: make("""
        F3E0C2 4A2412 B8461A FFFFFF E8B77A
        5A2A14 FBEAD0 F0A63C 3D1A0A 7D452C
        EADFCB 38301C 7C5A1E FFFFFF D9B98A
        """),
        .summer: make("""
        FFE27A 123A4A E2412F FFFFFF 7FDCEB
        17B5C9 04262B FFE45C 04262B 7ADFEA
        FFEFD6 3B2140 FF6B4A 2A0F0A FFD27A
        """),
        .winter: make("""
        E6F1FA 123250 2368B0 FFFFFF C6DDF0
        16324F EAF4FC 9BD1F5 16324F 2A5277
        F4F7FA 24303C 7B3F61 FFFFFF DCE6EE
        """),
        .newyear: make("""
        0E0E10 F4EBDA D4AF6A 0E0E10 2A2822
        10182B F0EBE0 F0C674 10182B 24335A
        F7F2E8 1C1A17 9A7226 FFFFFF E8DBC0
        """),
    ]

    /// headline, text, strong text, script, how the headline is set
    private static let fonts: [Mood: [Look]] = [
        .clean: type("""
        Poppins-SemiBold Poppins-Light Poppins-SemiBold Sacramento-Regular mixed -0.02
        AvenirNext-Heavy AvenirNext-Regular AvenirNext-DemiBold SnellRoundhand-Bold mixed -0.02
        HelveticaNeue-Bold HelveticaNeue HelveticaNeue-Medium Sacramento-Regular mixed -0.03
        DMSerifDisplay-Regular AvenirNext-Regular AvenirNext-DemiBold Sacramento-Regular mixed -0.01
        Futura-Bold AvenirNext-Regular Futura-Medium Pacifico-Regular mixed -0.02
        ArchivoBlack-Regular Poppins-Light Poppins-SemiBold Pacifico-Regular mixed -0.02
        """),
        .bold: type("""
        Anton-Regular Poppins-Light Poppins-SemiBold PermanentMarker-Regular caps 0
        BebasNeue-Regular Poppins-Light Poppins-SemiBold Pacifico-Regular caps 0.01
        ArchivoBlack-Regular Poppins-Light Poppins-SemiBold PermanentMarker-Regular caps -0.02
        Futura-CondensedExtraBold AvenirNext-Regular AvenirNext-Bold Pacifico-Regular caps 0
        Poppins-Black Poppins-Light Poppins-SemiBold PermanentMarker-Regular mixed -0.03
        AlfaSlabOne-Regular AvenirNext-Regular AvenirNext-DemiBold Lobster-Regular mixed 0
        Bungee-Regular AvenirNext-Regular AvenirNext-DemiBold Pacifico-Regular caps -0.01
        RubikMonoOne-Regular Poppins-Light Poppins-SemiBold PermanentMarker-Regular caps -0.04
        """),
        .elegant: type("""
        DMSerifDisplay-Regular AvenirNext-Regular AvenirNext-DemiBold GreatVibes-Regular mixed 0
        DMSerifDisplay-Italic AvenirNext-Regular AvenirNext-DemiBold GreatVibes-Regular mixed 0
        Didot-Bold Baskerville Baskerville-SemiBold SnellRoundhand-Bold mixed 0
        Italiana-Regular AvenirNext-Regular AvenirNext-Medium Sacramento-Regular mixed 0.01
        BodoniSvtyTwoITCTT-Book Baskerville Baskerville-SemiBold SnellRoundhand-Bold mixed 0
        YesevaOne-Regular AvenirNext-Regular AvenirNext-DemiBold GreatVibes-Regular mixed 0
        Baskerville-SemiBoldItalic Baskerville Baskerville-SemiBold GreatVibes-Regular mixed 0
        """),
        .luxe: type("""
        Didot-Bold AvenirNext-Regular AvenirNext-DemiBold GreatVibes-Regular mixed 0
        Italiana-Regular AvenirNext-Regular AvenirNext-DemiBold Sacramento-Regular caps 0.06
        AbrilFatface-Regular Baskerville Baskerville-SemiBold GreatVibes-Regular mixed 0
        Limelight-Regular AvenirNext-Regular AvenirNext-DemiBold SnellRoundhand-Bold mixed 0
        Copperplate-Bold Baskerville Baskerville-SemiBold SnellRoundhand-Bold mixed 0.02
        """),
        .playful: type("""
        LilitaOne AvenirNext-Medium AvenirNext-Bold Pacifico-Regular mixed 0
        Shrikhand-Regular AvenirNext-Medium AvenirNext-Bold Pacifico-Regular mixed 0
        Pacifico-Regular AvenirNext-Medium AvenirNext-Bold Pacifico-Regular mixed 0
        Bangers-Regular AvenirNext-Medium AvenirNext-Bold PermanentMarker-Regular caps 0.02
        ChalkboardSE-Bold ChalkboardSE-Regular ChalkboardSE-Bold Pacifico-Regular mixed 0
        Righteous-Regular Poppins-Light Poppins-SemiBold Pacifico-Regular mixed 0
        """),
        .natural: type("""
        YesevaOne-Regular AvenirNext-Regular AvenirNext-DemiBold Sacramento-Regular mixed 0
        DMSerifDisplay-Regular GillSans GillSans-SemiBold Sacramento-Regular mixed 0
        Georgia-Bold Georgia Georgia-Bold SnellRoundhand-Bold mixed -0.01
        Poppins-SemiBold Poppins-Light Poppins-SemiBold Sacramento-Regular mixed -0.02
        SpecialElite-Regular AvenirNext-Regular AvenirNext-DemiBold Sacramento-Regular mixed 0
        """),
        .retro: type("""
        AlfaSlabOne-Regular AmericanTypewriter AmericanTypewriter-Bold Lobster-Regular mixed 0
        Lobster-Regular AvenirNext-Medium AvenirNext-Bold Lobster-Regular mixed 0
        Shrikhand-Regular GillSans GillSans-Bold Pacifico-Regular mixed 0
        Righteous-Regular GillSans GillSans-Bold Lobster-Regular mixed 0
        BebasNeue-Regular AmericanTypewriter AmericanTypewriter-Bold Lobster-Regular caps 0.02
        Limelight-Regular GillSans GillSans-Bold Lobster-Regular mixed 0
        """),
        .tech: type("""
        Audiowide-Regular Poppins-Light Poppins-SemiBold PermanentMarker-Regular mixed -0.01
        Poppins-Black Poppins-Light Poppins-SemiBold PermanentMarker-Regular mixed -0.03
        HelveticaNeue-CondensedBlack HelveticaNeue HelveticaNeue-Bold PermanentMarker-Regular caps 0
        Menlo-Bold Menlo-Regular Menlo-Bold VT323-Regular mixed -0.03
        BebasNeue-Regular Poppins-Light Poppins-SemiBold VT323-Regular caps 0.02
        """),
    ]

    static var allFonts: Set<String> { Set(fonts.values.flatMap { $0 }.flatMap { [$0.head, $0.body, $0.strong, $0.script] }) }
}
