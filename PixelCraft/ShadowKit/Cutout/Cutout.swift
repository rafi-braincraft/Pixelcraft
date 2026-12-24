//
//  Cutout.swift
//  ShadowKit
//

import CoreGraphics
import CoreImage
import Foundation
import Vision

extension Shadow3D {
    /// Background removal on the device, with Apple's subject lifting (Vision's foreground instance mask, the model
    /// behind "Lift subject from background"). Needs iOS 17 or macOS 14. Does not use the shadow model, so an app can
    /// use it on its own.
    ///
    /// The results keep the photo's full frame (the subject stays where it was, the rest turns transparent), which is
    /// what the shadow needs: room for the shadow to fall. Pass `croppedToSubject: true` for a tight cutout instead.
    @available(iOS 17.0, macOS 14.0, *)
    nonisolated public enum Cutout {
        /// The photo with its background removed: premultiplied RGBA, alpha = the subject. Runs off the calling thread.
        /// Throws `Failure.noSubject` when Vision finds nothing to lift.
        public static func removeBackground(from photo: CGImage, croppedToSubject: Bool = false) async throws -> CGImage {
            try await Task.detached(priority: .userInitiated) {
                try removeBackgroundNow(from: photo, croppedToSubject: croppedToSubject)
            }.value
        }

        /// A cutout ready for the shadow: the image itself if it is already a cutout (has transparency), otherwise the
        /// photo with its background removed. Optionally padded to `canvasAspect` (width / height) so the shadow has room.
        public static func makeCutout(from image: CGImage, canvasAspect: CGFloat? = nil) async throws -> CGImage {
            let cut = Images.hasTransparency(image) ? image : try await removeBackground(from: image)
            return canvasAspect.map { Images.padded(cut, toAspect: $0) } ?? cut
        }

        /// The subject mask alone: grayscale at the photo's size, white = subject (soft at the edges).
        public static func subjectMask(of photo: CGImage) async throws -> CGImage {
            try await Task.detached(priority: .userInitiated) {
                let (request, handler) = try perform(photo)
                guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
                    throw Failure.noSubject
                }
                let buffer = try observation.generateScaledMaskForImage(forInstances: observation.allInstances, from: handler)
                return try cgImage(CIImage(cvPixelBuffer: buffer), format: .L8, colorSpace: CGColorSpaceCreateDeviceGray())
            }.value
        }

        /// Synchronous `removeBackground`: blocks the calling thread for the whole request (tens to hundreds of
        /// milliseconds), so never call it on the main thread.
        public static func removeBackgroundNow(from photo: CGImage, croppedToSubject: Bool = false) throws -> CGImage {
            let (request, handler) = try perform(photo)
            guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
                throw Failure.noSubject
            }
            let buffer = try observation.generateMaskedImage(ofInstances: observation.allInstances, from: handler,
                                                             croppedToInstancesExtent: croppedToSubject)
            return try cgImage(CIImage(cvPixelBuffer: buffer), format: .RGBA8,
                               colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
        }

        private static func perform(_ photo: CGImage) throws -> (VNGenerateForegroundInstanceMaskRequest, VNImageRequestHandler) {
            let request = VNGenerateForegroundInstanceMaskRequest().ready
            let handler = VNImageRequestHandler(cgImage: photo, options: [:])
            try handler.perform([request])
            return (request, handler)
        }

        private static func cgImage(_ ci: CIImage, format: CIFormat, colorSpace: CGColorSpace) throws -> CGImage {
            guard let cg = CIContext().createCGImage(ci, from: ci.extent, format: format, colorSpace: colorSpace) else {
                throw Failure.imageConversion
            }
            return cg
        }
    }
}
