import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

/// Photo looks built from Core Image. Each preset can be dialled down with an intensity.
nonisolated enum FilterKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case none = "Original", vivid = "Vivid", warm = "Warm", cool = "Cool", golden = "Golden", teal = "Teal & Orange",
         matte = "Matte", fade = "Fade", dramatic = "Dramatic", chrome = "Chrome", instant = "Instant",
         process = "Process", transfer = "Transfer", mono = "Mono", tonal = "Tonal", noir = "Noir"

    var id: Self { self }

    func apply(_ input: CIImage, intensity: Double) -> CIImage {
        guard self != .none, intensity > 0 else { return input }
        let filtered = full(input)
        guard intensity < 0.999 else { return filtered }
        let mix = CIFilter.dissolveTransition()
        mix.inputImage = input
        mix.targetImage = filtered
        mix.time = Float(intensity)
        return mix.outputImage?.cropped(to: input.extent) ?? filtered
    }

    private func full(_ img: CIImage) -> CIImage {
        switch self {
        case .none: return img
        case .vivid: return Self.controls(img, saturation: 1.35, contrast: 1.08).applyingFilter("CIVibrance", parameters: ["inputAmount": 0.3])
        case .warm: return Self.temperature(img, 1)
        case .cool: return Self.temperature(img, -1)
        case .golden: return Self.vignette(Self.controls(Self.temperature(img, 1.4), saturation: 1.1, contrast: 1.04), 0.6)
        case .teal:
            let m = img.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 1.08, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: 1.0, z: 0.02, w: 0),
                "inputBVector": CIVector(x: 0, y: 0.08, z: 0.95, w: 0), "inputBiasVector": CIVector(x: 0, y: 0, z: 0.03, w: 0),
            ])
            return Self.controls(m, saturation: 1.15, contrast: 1.1)
        case .matte:
            let curve = img.applyingFilter("CIToneCurve", parameters: [
                "inputPoint0": CIVector(x: 0, y: 0.09), "inputPoint1": CIVector(x: 0.25, y: 0.27),
                "inputPoint2": CIVector(x: 0.5, y: 0.5), "inputPoint3": CIVector(x: 0.75, y: 0.73),
                "inputPoint4": CIVector(x: 1, y: 0.94),
            ])
            return Self.controls(curve, saturation: 0.88, contrast: 1)
        case .fade: return img.applyingFilter("CIPhotoEffectFade")
        case .dramatic: return Self.vignette(Self.controls(img, saturation: 0.85, contrast: 1.3), 1.0)
        case .chrome: return img.applyingFilter("CIPhotoEffectChrome")
        case .instant: return img.applyingFilter("CIPhotoEffectInstant")
        case .process: return img.applyingFilter("CIPhotoEffectProcess")
        case .transfer: return img.applyingFilter("CIPhotoEffectTransfer")
        case .mono: return img.applyingFilter("CIPhotoEffectMono")
        case .tonal: return img.applyingFilter("CIPhotoEffectTonal")
        case .noir: return img.applyingFilter("CIPhotoEffectNoir")
        }
    }

    static func controls(_ img: CIImage, brightness: Double = 0, saturation: Double = 1, contrast: Double = 1) -> CIImage {
        img.applyingFilter("CIColorControls", parameters: [
            kCIInputBrightnessKey: brightness, kCIInputSaturationKey: saturation, kCIInputContrastKey: contrast,
        ])
    }

    /// `amount` -1 (cool) ... +1 (warm).
    static func temperature(_ img: CIImage, _ amount: Double, tint: Double = 0) -> CIImage {
        img.applyingFilter("CITemperatureAndTint", parameters: [
            "inputNeutral": CIVector(x: 6500, y: 0),
            "inputTargetNeutral": CIVector(x: 6500 + amount * 2000, y: tint * 50),
        ])
    }

    static func vignette(_ img: CIImage, _ intensity: Double) -> CIImage {
        img.applyingFilter("CIVignette", parameters: [kCIInputIntensityKey: intensity, kCIInputRadiusKey: 1.6])
            .cropped(to: img.extent)
    }
}

nonisolated extension Adjustments {
    func apply(_ img: CIImage) -> CIImage {
        guard !isIdentity else { return img }
        var out = img
        if brightness != 0 || contrast != 0 || saturation != 0 {
            out = FilterKind.controls(out, brightness: brightness * 0.25, saturation: 1 + saturation, contrast: 1 + contrast * 0.5)
        }
        if vibrance != 0 { out = out.applyingFilter("CIVibrance", parameters: ["inputAmount": vibrance]) }
        if temperature != 0 || tint != 0 { out = FilterKind.temperature(out, temperature, tint: tint) }
        return out.cropped(to: img.extent)
    }
}

/// Per-region colour change used by Recolor: hue rotation plus tone controls.
nonisolated struct RecolorSettings: Equatable, Sendable {
    var hue = 0.0          // -180...180 degrees
    var saturation = 0.0   // -1...1
    var blacks = 0.0, shadows = 0.0, midtones = 0.0, highlights = 0.0, whites = 0.0 // -1...1

    func apply(_ img: CIImage) -> CIImage {
        var out = img
        if hue != 0 { out = out.applyingFilter("CIHueAdjust", parameters: [kCIInputAngleKey: hue * .pi / 180]) }
        if saturation != 0 { out = FilterKind.controls(out, saturation: 1 + saturation) }
        if blacks != 0 || shadows != 0 || midtones != 0 || highlights != 0 || whites != 0 {
            func c(_ v: Double) -> Double { min(max(v, 0), 1) }
            out = out.applyingFilter("CIToneCurve", parameters: [
                "inputPoint0": CIVector(x: 0, y: c(0 + blacks * 0.2)),
                "inputPoint1": CIVector(x: 0.25, y: c(0.25 + shadows * 0.15)),
                "inputPoint2": CIVector(x: 0.5, y: c(0.5 + midtones * 0.15)),
                "inputPoint3": CIVector(x: 0.75, y: c(0.75 + highlights * 0.15)),
                "inputPoint4": CIVector(x: 1, y: c(1 + whites * 0.2)),
            ])
        }
        return out.cropped(to: img.extent)
    }
}
