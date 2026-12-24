//
//  Export.swift
//  ShadowKit
//

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
#if canImport(CoreTransferable)
import CoreTransferable
#endif

extension Shadow3D {
    /// Encoding finished pictures, cutouts and shadow layers for saving or sharing.
    nonisolated public enum Export {
        nonisolated public enum Format: String, CaseIterable, Sendable {
            /// Lossless, keeps transparency.
            case png
            /// Smaller, no transparency: transparent parts are flattened onto `background`.
            case jpeg
            /// Smallest, keeps transparency (iOS 11+, macOS 10.13+).
            case heic

            public var type: UTType {
                switch self {
                case .png: .png
                case .jpeg: .jpeg
                case .heic: .heic
                }
            }

            public var fileExtension: String { type.preferredFilenameExtension ?? rawValue }
        }

        /// PNG data (keeps transparency).
        public static func pngData(_ image: CGImage) -> Data? { data(image, format: .png) }

        /// JPEG data at `quality` 0...1. JPEG has no alpha, so the image is first drawn on `background` (sRGB 0...1).
        public static func jpegData(_ image: CGImage, quality: Double = 0.9, background: SIMD3<Float> = SIMD3(1, 1, 1)) -> Data? {
            data(image, format: .jpeg, quality: quality, background: background)
        }

        /// HEIC data at `quality` 0...1 (keeps transparency).
        public static func heicData(_ image: CGImage, quality: Double = 0.9) -> Data? {
            data(image, format: .heic, quality: quality)
        }

        /// Encoded data in any `Format`. `quality` applies to JPEG and HEIC; `background` only to JPEG.
        public static func data(_ image: CGImage, format: Format, quality: Double = 0.9,
                                background: SIMD3<Float> = SIMD3(1, 1, 1)) -> Data? {
            var source = image
            if format == .jpeg, image.alphaInfo != .none, image.alphaInfo != .noneSkipLast, image.alphaInfo != .noneSkipFirst {
                guard let flat = flattened(image, on: background) else { return nil }
                source = flat
            }
            let out = NSMutableData()
            guard let dst = CGImageDestinationCreateWithData(out, format.type.identifier as CFString, 1, nil) else { return nil }
            var props: [CFString: Any] = [:]
            if format != .png { props[kCGImageDestinationLossyCompressionQuality] = min(max(quality, 0), 1) }
            CGImageDestinationAddImage(dst, source, props as CFDictionary)
            return CGImageDestinationFinalize(dst) ? out as Data : nil
        }

        /// Writes the image to `url`, in the format its extension names (png, jpg/jpeg, heic); PNG if it names none of these.
        public static func write(_ image: CGImage, to url: URL, quality: Double = 0.9) throws {
            let ext = url.pathExtension.lowercased()
            let format: Format = ["jpg", "jpeg"].contains(ext) ? .jpeg : ext == "heic" ? .heic : .png
            guard let data = data(image, format: format, quality: quality) else { throw Failure.imageConversion }
            try data.write(to: url, options: .atomic)
        }

        static func flattened(_ image: CGImage, on background: SIMD3<Float>) -> CGImage? {
            guard let ctx = Images.context(width: image.width, height: image.height) else { return nil }
            let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
            ctx.setFillColor(Compositor.cgColor(background))
            ctx.fill(rect)
            ctx.draw(image, in: rect)
            return ctx.makeImage()
        }
    }

    #if canImport(CoreTransferable)
    /// A picture for SwiftUI's `ShareLink`, drag and drop or the pasteboard, encoded as PNG only when it is actually
    /// shared: `ShareLink(item: Shadow3D.ExportedImage(image), preview: ...)`. For JPEG or HEIC, share the data or a
    /// file from `Export` instead.
    @available(iOS 16.0, macOS 13.0, *)
    nonisolated public struct ExportedImage: Transferable, Sendable {
        /// File name without extension.
        public let fileName: String
        private let make: @Sendable () -> CGImage?

        public init(_ image: CGImage, fileName: String = "shadow") {
            self.fileName = fileName
            make = { image }
        }

        /// A picture drawn only when it is shared (for example a full-size `Compositor.dropShadow`).
        public init(fileName: String = "shadow", render: @escaping @Sendable () -> CGImage?) {
            self.fileName = fileName
            make = render
        }

        /// The picture (drawn now if it was given as `render`).
        public func makeImage() -> CGImage? { make() }

        public static var transferRepresentation: some TransferRepresentation {
            DataRepresentation(exportedContentType: .png) { (item: ExportedImage) in
                guard let image = item.makeImage(), let data = Export.pngData(image) else { throw Failure.imageConversion }
                return data
            }
            .suggestedFileName { (item: ExportedImage) in "\(item.fileName).png" }
        }
    }
    #endif
}
