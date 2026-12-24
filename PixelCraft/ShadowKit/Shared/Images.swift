//
//  Images.swift
//  ShadowKit
//

import CoreGraphics
import Foundation
import ImageIO
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

extension Shadow3D {
    /// Reading images, telling a cutout from a photo, and making room around a subject for its shadow.
    nonisolated public enum Images {
        static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        static let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

        /// Decodes image data (PNG, JPEG, HEIC, ...) with its EXIF orientation applied. `maxPixelSize` limits the long
        /// side (nil = full size); 1600 is plenty for a phone screen and for sharing, and keeps the shadow fast.
        public static func load(_ data: Data, maxPixelSize: Int? = 1600) -> CGImage? {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
            return load(source, maxPixelSize: maxPixelSize)
        }

        /// Decodes an image file, as `load(_:maxPixelSize:)`.
        public static func load(contentsOf url: URL, maxPixelSize: Int? = 1600) -> CGImage? {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            return load(source, maxPixelSize: maxPixelSize)
        }

        private static func load(_ source: CGImageSource, maxPixelSize: Int?) -> CGImage? {
            let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
            let w = props[kCGImagePropertyPixelWidth] as? Int ?? 0, h = props[kCGImagePropertyPixelHeight] as? Int ?? 0
            let orientation = props[kCGImagePropertyOrientation] as? UInt32 ?? 1
            // full size and upright: decode exactly, without the thumbnail path's resampling
            if orientation == 1, maxPixelSize == nil || maxPixelSize! >= max(w, h) {
                return CGImageSourceCreateImageAtIndex(source, 0, nil)
            }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize ?? max(w, h),
            ]
            return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        }

        /// True when at least 1% of the image is transparent, i.e. it is already a cutout and needs no background removal.
        public static func hasTransparency(_ image: CGImage) -> Bool {
            switch image.alphaInfo {
            case .none, .noneSkipFirst, .noneSkipLast: return false
            default: break
            }
            let side = 64
            var px = [UInt8](repeating: 0, count: side * side * 4)
            let drawn: Bool = px.withUnsafeMutableBytes { ptr in
                guard let ctx = CGContext(data: ptr.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                          bytesPerRow: side * 4, space: colorSpace, bitmapInfo: bitmapInfo) else { return false }
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
                return true
            }
            guard drawn else { return false }
            let transparent = stride(from: 3, to: px.count, by: 4).filter { px[$0] < 128 }.count
            return transparent * 100 >= side * side
        }

        /// The image on a larger transparent canvas with the given aspect (width / height), bottom-aligned and
        /// horizontally centred, so the shadow has room to fall. The shadow is only drawn inside the canvas, so a
        /// tightly framed cutout needs this (4:3 suits most products). Returns the image unchanged if it already has
        /// that aspect or is wider.
        public static func padded(_ image: CGImage, toAspect aspect: CGFloat) -> CGImage {
            let w = CGFloat(image.width), h = CGFloat(image.height)
            var cw = w, ch = h
            if w / h < aspect { cw = (h * aspect).rounded() } else { ch = (w / aspect).rounded() }
            guard cw > w + 0.5 || ch > h + 0.5,
                  let ctx = CGContext(data: nil, width: Int(cw), height: Int(ch), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: colorSpace, bitmapInfo: bitmapInfo)
            else { return image }
            ctx.draw(image, in: CGRect(x: ((cw - w) / 2).rounded(), y: 0, width: w, height: h))   // y-up: bottom edge
            return ctx.makeImage() ?? image
        }

        /// The subject's bounding box in pixels (origin top-left), from pixels at least half opaque; nil if there are none.
        public static func subjectBounds(of image: CGImage) -> CGRect? {
            let (bytes, w, h) = premultipliedBytes(of: image)
            var x0 = w, x1 = -1, y0 = h, y1 = -1
            for y in 0..<h {
                for x in 0..<w where bytes[(y * w + x) * 4 + 3] > 127 {
                    x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
                }
            }
            guard x1 >= x0 else { return nil }
            return CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
        }

        /// Premultiplied sRGB RGBA8 bytes, row 0 at the top.
        static func premultipliedBytes(of image: CGImage) -> (bytes: [UInt8], width: Int, height: Int) {
            let w = image.width, h = image.height
            var bytes = [UInt8](repeating: 0, count: w * h * 4)
            bytes.withUnsafeMutableBytes { ptr in
                let ctx = CGContext(data: ptr.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                    bytesPerRow: w * 4, space: colorSpace, bitmapInfo: bitmapInfo)!
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
            return (bytes, w, h)
        }

        /// An sRGB context of the given size, premultiplied RGBA8, transparent.
        static func context(width: Int, height: Int) -> CGContext? {
            CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                      space: colorSpace, bitmapInfo: bitmapInfo)
        }

        #if canImport(UIKit)
        /// A `CGImage` with the `UIImage`'s orientation applied (photos from the camera are often stored rotated).
        public static func cgImage(from image: UIImage) -> CGImage? {
            if image.imageOrientation == .up, let cg = image.cgImage { return cg }
            let format = UIGraphicsImageRendererFormat()
            format.scale = image.scale
            format.opaque = false
            return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: image.size))
            }.cgImage
        }
        #endif

        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        /// The `NSImage`'s best representation as a `CGImage`.
        public static func cgImage(from image: NSImage) -> CGImage? {
            var rect = CGRect(origin: .zero, size: image.size)
            return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
        }
        #endif
    }
}
