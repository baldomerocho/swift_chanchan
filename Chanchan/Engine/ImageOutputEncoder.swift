import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ExportImageFormat: String, CaseIterable, Identifiable, Codable, Sendable {
    case png
    case jpeg
    case heic
    case tiff

    var id: String { rawValue }

    var title: String {
        switch self {
        case .png: return "PNG (Sin pérdida + Alfa)"
        case .jpeg: return "JPEG (Ligero)"
        case .heic: return "HEIC (Alta eficiencia)"
        case .tiff: return "TIFF (Sin compresión)"
        }
    }

    var fileExtension: String {
        switch self {
        case .png: return "png"
        case .jpeg: return "jpg"
        case .heic: return "heic"
        case .tiff: return "tiff"
        }
    }

    var utType: UTType {
        switch self {
        case .png: return .png
        case .jpeg: return .jpeg
        case .heic: return .heic
        case .tiff: return .tiff
        }
    }

    var supportsAlpha: Bool {
        self != .jpeg
    }
}

enum ImageOutputEncoder {
    /// Encodes a CGImage into PNG, JPEG, HEIC, or TIFF. Automatically flattens onto a neutral backdrop for JPEG.
    static func encode(
        _ image: CGImage,
        format: ExportImageFormat = .png,
        quality: Double = 0.92
    ) throws -> Data {
        let finalImage: CGImage
        if !format.supportsAlpha {
            finalImage = flattenForOpaqueFormat(image) ?? image
        } else {
            finalImage = image
        }

        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(
            data as CFMutableData,
            format.utType.identifier as CFString,
            1,
            nil
        ) else {
            throw OffscreenRenderError.pngEncodingFailed
        }

        let clampedQuality = max(0.1, min(1.0, quality))
        var props: [CFString: Any] = [:]
        if format == .jpeg || format == .heic {
            props[kCGImageDestinationLossyCompressionQuality] = clampedQuality
        }
        CGImageDestinationAddImage(dest, finalImage, props.isEmpty ? nil : (props as CFDictionary))
        guard CGImageDestinationFinalize(dest) else {
            throw OffscreenRenderError.pngEncodingFailed
        }
        return data as Data
    }

    private static func flattenForOpaqueFormat(_ image: CGImage) -> CGImage? {
        let w = image.width
        let h = image.height
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }

        ctx.setFillColor(CGColor(srgbRed: 0.08, green: 0.09, blue: 0.12, alpha: 1.0))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()
    }
}
