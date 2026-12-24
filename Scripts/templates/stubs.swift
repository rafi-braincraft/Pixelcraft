// Stand-ins for the parts of the app that the template code touches but a command line tool doesn't need.
import CoreGraphics
import Foundation
import UIKit
import SwiftUI
nonisolated enum AssetStore {
    nonisolated(unsafe) static let cache: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.totalCostLimit = 300 << 20; return c }()
    static func url(_ id: String) -> URL { FileManager.default.temporaryDirectory.appending(path: "tplassets-" + id) }
    static func load(_ id: String) -> CGImage? {
        if let c = cache.object(forKey: id as NSString) { return c }
        if let made = TemplateArt.picture(id) { cache.setObject(made, forKey: id as NSString, cost: made.bytesPerRow * made.height); return made }
        return (try? Data(contentsOf: url(id))).flatMap { ImageKit.load($0, maxPixelSize: 4000) }
    }
}
nonisolated struct ShadowEngine { static let shared = ShadowEngine(); struct S { var image: CGImage; var unitRect: CGRect }; func shadow(_ i: CGImage, key: String, style: ShadowStyle, preview: Bool) async throws -> S { throw AppError("none") } }
nonisolated enum OnDeviceAI { static func qrCode(_ t: String, color: CGColor, pixels: Int) -> CGImage? {
    let f = CIFilter(name: "CIQRCodeGenerator")!; f.setValue(Data(t.utf8), forKey: "inputMessage"); f.setValue("M", forKey: "inputCorrectionLevel")
    return f.outputImage.map { $0.transformed(by: .init(scaleX: 12, y: 12)) }.flatMap { ImageKit.ciContext.createCGImage($0, from: $0.extent) } } }
nonisolated final class MovieWriter { var size: CGSize; init(size: CGSize, fps: Int32, seconds: Double) async throws { self.size = size }; func draw(_ f: (CGContext) -> Void) async throws {}; func finish() async throws -> URL { throw AppError("no") } }
nonisolated extension RGBA { var luminance: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b } }
