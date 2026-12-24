//
//  Shadow3D.swift
//  ShadowKit
//

import Foundation

/// ShadowKit: on-device background removal and object-aware 3D product shadows, as a drop-in folder of sources.
///
/// Everything lives under this one name, so the folder can be added to any app target without clashing with the
/// app's own types. The parts:
///
/// - `Shadow3D.Cutout` (folder `Cutout/`): removes the background from a photo (Apple's Vision subject lifting).
/// - `Shadow3D.Engine` (folder `Shadow/`): the 3D shadow. Reads the product's shape once per cutout with a Core ML model,
///   then renders the shadow for any light in Metal, in tens of milliseconds.
/// - `Shadow3D.Compositor` and `Shadow3D.Export` (folder `Shared/`): put a shadow under a cutout, on a backdrop or
///   transparent, and encode the result as PNG, JPEG or HEIC.
/// - `Shadow3D.makeImage(from:...)` (folder `Pipeline/`): photo -> cutout -> shadow -> finished picture in one call.
///
/// `Shared/` is always needed. Keep `Cutout/`, `Shadow/` or both; `Pipeline/` needs both. See README.md in this folder.
/// Nothing leaves the device.
nonisolated public enum Shadow3D {
    /// Version of this folder's API.
    public static let version = "1.0.0"

    /// What can go wrong in ShadowKit.
    nonisolated public enum Failure: LocalizedError, Equatable, Sendable {
        /// The image has no opaque pixels, so there is no subject to cast a shadow.
        case emptyCutout
        /// Background removal found no subject in the photo.
        case noSubject
        /// The shadow model (ShadowShape.mlmodelc) is not in the app bundle and no model URL was given.
        case modelNotFound
        /// The shadow model gave maps that cannot be right on every compute unit tried (see `Engine.diagnostics`).
        case modelOutputInvalid
        /// This device has no Metal GPU.
        case noMetalDevice
        case shaderCompilation(String)
        /// A buffer, texture or image could not be made.
        case resourceCreation
        /// An image could not be read, converted or encoded.
        case imageConversion

        public var errorDescription: String? {
            switch self {
            case .emptyCutout: "The image has no subject: all of it is transparent."
            case .noSubject: "No subject was found in the photo."
            case .modelNotFound: "The shadow model ShadowShape.mlmodelc is not in the app bundle."
            case .modelOutputInvalid: "The shadow model gave unusable output on this device."
            case .noMetalDevice: "This device has no Metal GPU."
            case .shaderCompilation(let message): "The shadow shaders did not compile: \(message)"
            case .resourceCreation: "A GPU or image resource could not be created."
            case .imageConversion: "The image could not be read, converted or encoded."
            }
        }
    }
}
