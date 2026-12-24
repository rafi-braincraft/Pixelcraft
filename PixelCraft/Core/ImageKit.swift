import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// Image helpers shared by the editor, the tools and the AI layer. Everything here is
/// thread-safe and can run off the main actor.
nonisolated enum ImageKit {
    static let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
    static let ciContext = CIContext(options: [.cacheIntermediates: false])

    // MARK: Decoding

    /// Decodes with EXIF orientation applied, at most `maxPixelSize` on the long side.
    static func load(_ data: Data, maxPixelSize: Int = 2400) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func load(url: URL, maxPixelSize: Int = 2400) -> CGImage? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return load(data, maxPixelSize: maxPixelSize)
    }

    // MARK: Encoding

    static func pngData(_ image: CGImage) -> Data? { encode(image, type: .png, quality: nil) }

    static func jpegData(_ image: CGImage, quality: Double = 0.95) -> Data? {
        encode(flattened(image, on: CGColor(red: 1, green: 1, blue: 1, alpha: 1)), type: .jpeg, quality: quality)
    }

    static func encode(_ image: CGImage, type: UTType, quality: Double?) -> Data? {
        let data = NSMutableData()
        guard let dst = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else { return nil }
        var props: [CFString: Any] = [:]
        if let quality { props[kCGImageDestinationLossyCompressionQuality] = quality }
        CGImageDestinationAddImage(dst, image, props as CFDictionary)
        return CGImageDestinationFinalize(dst) ? data as Data : nil
    }

    /// `data:` URI accepted by fal.ai as a file input. Opaque images go as JPEG (small), images
    /// with transparency as PNG.
    static func dataURI(_ image: CGImage, maxSide: Int = 2048, forcePNG: Bool = false) -> String? {
        let img = downscaled(image, maxSide: maxSide)
        if !forcePNG && !hasAlpha(img), let jpg = jpegData(img, quality: 0.92) {
            return "data:image/jpeg;base64," + jpg.base64EncodedString()
        }
        guard let png = pngData(img) else { return nil }
        return "data:image/png;base64," + png.base64EncodedString()
    }

    // MARK: Geometry

    static func size(_ image: CGImage) -> CGSize { CGSize(width: image.width, height: image.height) }

    static func context(width: Int, height: Int) -> CGContext? {
        CGContext(data: nil, width: max(width, 1), height: max(height, 1), bitsPerComponent: 8, bytesPerRow: 0,
                  space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    static func downscaled(_ image: CGImage, maxSide: Int) -> CGImage {
        let long = max(image.width, image.height)
        guard long > maxSide else { return image }
        let s = Double(maxSide) / Double(long)
        return resized(image, to: CGSize(width: (Double(image.width) * s).rounded(), height: (Double(image.height) * s).rounded())) ?? image
    }

    static func resized(_ image: CGImage, to size: CGSize, quality: CGInterpolationQuality = .high) -> CGImage? {
        guard let ctx = context(width: Int(size.width), height: Int(size.height)) else { return nil }
        ctx.interpolationQuality = quality
        ctx.draw(image, in: CGRect(origin: .zero, size: size))
        return ctx.makeImage()
    }

    /// Draws `image` over a solid colour, removing transparency.
    static func flattened(_ image: CGImage, on color: CGColor) -> CGImage {
        guard hasAlpha(image), let ctx = context(width: image.width, height: image.height) else { return image }
        ctx.setFillColor(color)
        ctx.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return ctx.makeImage() ?? image
    }

    /// Crops to the bounding box of non-transparent pixels, with `padding` pixels around it.
    static func trimmed(_ image: CGImage, padding: Int = 0) -> CGImage {
        guard hasAlpha(image), let box = opaqueBounds(image) else { return image }
        let r = box.insetBy(dx: -CGFloat(padding), dy: -CGFloat(padding))
            .intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return image.cropping(to: r) ?? image
    }

    /// Bounding box of pixels with alpha > 8, in top-left image coordinates.
    static func opaqueBounds(_ image: CGImage) -> CGRect? {
        let w = image.width, h = image.height
        var px = [UInt8](repeating: 0, count: w * h)
        let ok: Bool = px.withUnsafeMutableBytes { ptr in
            guard let ctx = CGContext(data: ptr.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
            else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            let row = y * w
            for x in 0..<w where px[row + x] > 8 {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    static func hasAlpha(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return false
        default: return true
        }
    }

    /// True when at least 1% of the image is transparent, i.e. it is already a cutout.
    static func isCutout(_ image: CGImage) -> Bool {
        guard hasAlpha(image) else { return false }
        let side = 64
        var px = [UInt8](repeating: 0, count: side * side)
        let drawn: Bool = px.withUnsafeMutableBytes { ptr in
            guard let ctx = CGContext(data: ptr.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return false }
        return px.filter { $0 < 128 }.count * 100 >= side * side
    }

    // MARK: Masks

    /// Grayscale mask (white = alpha) from an image's alpha channel, the same size.
    static func alphaMask(of image: CGImage, inverted: Bool = false, dilate: Double = 0) -> CGImage? {
        var ci = CIImage(cgImage: image)
        // Alpha into RGB, opaque.
        ci = ci.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 1),
        ])
        if dilate > 0 {
            ci = ci.applyingFilter("CIMorphologyMaximum", parameters: [kCIInputRadiusKey: dilate]).cropped(to: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        } else if dilate < 0 {
            ci = ci.applyingFilter("CIMorphologyMinimum", parameters: [kCIInputRadiusKey: -dilate]).cropped(to: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        if inverted { ci = ci.applyingFilter("CIColorInvert") }
        return ciContext.createCGImage(ci, from: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }

    /// Applies a grayscale mask (white = keep) to an image's alpha.
    static func applyMask(_ mask: CGImage, to image: CGImage) -> CGImage? {
        let base = CIImage(cgImage: image)
        let m = CIImage(cgImage: mask).transformed(by: CGAffineTransform(scaleX: CGFloat(image.width) / CGFloat(mask.width),
                                                                         y: CGFloat(image.height) / CGFloat(mask.height)))
        let out = base.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: m,
        ])
        return ciContext.createCGImage(out, from: base.extent, format: .RGBA8, colorSpace: sRGB)
    }

    /// Composites `top` over `bottom` (same size output as bottom).
    static func composite(_ top: CGImage, over bottom: CGImage) -> CGImage? {
        guard let ctx = context(width: bottom.width, height: bottom.height) else { return nil }
        let r = CGRect(x: 0, y: 0, width: bottom.width, height: bottom.height)
        ctx.draw(bottom, in: r)
        ctx.draw(top, in: r)
        return ctx.makeImage()
    }

    /// Solid colour image.
    static func solid(_ color: CGColor, size: CGSize) -> CGImage? {
        guard let ctx = context(width: Int(size.width), height: Int(size.height)) else { return nil }
        ctx.setFillColor(color)
        ctx.fill(CGRect(origin: .zero, size: size))
        return ctx.makeImage()
    }

    static func rotated(_ image: CGImage, radians: Double, cropToFill: Bool) -> CGImage? {
        let ci = CIImage(cgImage: image)
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let rotatedImage = ci.transformed(by: CGAffineTransform(translationX: -w / 2, y: -h / 2)
            .concatenating(CGAffineTransform(rotationAngle: radians))
            .concatenating(CGAffineTransform(translationX: w / 2, y: h / 2)))
        var rect = CGRect(x: 0, y: 0, width: w, height: h)
        if cropToFill {
            // Largest axis-aligned rectangle of the same aspect inside the rotated image.
            let a = abs(radians), c = cos(a), s = sin(a)
            let scale = min(w / (w * c + h * s), h / (w * s + h * c))
            rect = CGRect(x: w * (1 - scale) / 2, y: h * (1 - scale) / 2, width: w * scale, height: h * scale).integral
        }
        return ciContext.createCGImage(rotatedImage, from: rect, format: .RGBA8, colorSpace: sRGB)
    }

    static func uiImage(_ image: CGImage) -> UIImage { UIImage(cgImage: image) }

    /// Thumbnail-size JPEG for grids.
    static func thumbnail(_ image: CGImage, maxSide: Int = 480) -> CGImage { downscaled(image, maxSide: maxSide) }
}

/// Runs throwing work on a background thread.
nonisolated func inBackground<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
    try await Task.detached(priority: .userInitiated) { try work() }.value
}

nonisolated func backgroundValue<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
    await Task.detached(priority: .userInitiated) { work() }.value
}

nonisolated struct AppError: LocalizedError {
    var message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
