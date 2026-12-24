import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

/// Shared background renderer for OffscreenRenderer (PNG/JPEG/HEIC/TIFF) and VideoExporter (MP4/MOV/GIF),
/// supporting preset gradients, custom solid colors, custom angled gradients, and custom blurred images.
@MainActor
enum BackgroundRenderer {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    static func makeCGImage(
        style: ViewportBackgroundStyle,
        custom: CustomBackgroundConfig,
        backgroundImage: CGImage?,
        width: Int,
        height: Int
    ) -> CGImage? {
        if style.isTransparent {
            return nil
        }

        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }

        let rect = CGRect(x: 0, y: 0, width: width, height: height)

        switch style {
        case .transparent:
            return nil

        case .customSolid:
            ctx.setFillColor(custom.color1.cgColor)
            ctx.fill(rect)

        case .customGradient:
            drawAngledGradient(
                in: ctx,
                rect: rect,
                color1: custom.color1.cgColor,
                color2: custom.color2.cgColor,
                angleDegrees: custom.gradientAngleDegrees,
                colorSpace: cs
            )

        case .customImage:
            if let src = backgroundImage {
                let processed: CGImage
                if custom.imageBlurRadius > 0.5 {
                    processed = applyGaussianBlur(to: src, radius: custom.imageBlurRadius) ?? src
                } else {
                    processed = src
                }
                let srcW = CGFloat(processed.width)
                let srcH = CGFloat(processed.height)
                let scale = max(rect.width / max(1, srcW), rect.height / max(1, srcH))
                let drawW = srcW * scale
                let drawH = srcH * scale
                let drawX = (rect.width - drawW) * 0.5
                let drawY = (rect.height - drawH) * 0.5
                ctx.interpolationQuality = .high
                ctx.draw(processed, in: CGRect(x: drawX, y: drawY, width: drawW, height: drawH))
            } else {
                drawAngledGradient(
                    in: ctx,
                    rect: rect,
                    color1: custom.color1.cgColor,
                    color2: custom.color2.cgColor,
                    angleDegrees: 135,
                    colorSpace: cs
                )
            }

        case .studioDark, .studioLight, .gradientIndigo, .gradientSunset:
            let (topColor, bottomColor) = style.gradientColors
            drawAngledGradient(
                in: ctx,
                rect: rect,
                color1: topColor.cgColor,
                color2: bottomColor.cgColor,
                angleDegrees: 135,
                colorSpace: cs
            )
        }

        return ctx.makeImage()
    }

    private static func drawAngledGradient(
        in ctx: CGContext,
        rect: CGRect,
        color1: CGColor,
        color2: CGColor,
        angleDegrees: Double,
        colorSpace: CGColorSpace
    ) {
        guard let gradient = CGGradient(
            colorsSpace: colorSpace,
            colors: [color1, color2] as CFArray,
            locations: [0.0, 1.0]
        ) else { return }

        // Standard CoreGraphics bottom-left origin; compute start/end from center along angle
        let rad = angleDegrees * .pi / 180.0
        let dx = cos(rad)
        let dy = -sin(rad)
        let halfDiag = hypot(rect.width, rect.height) * 0.5
        let cx = rect.midX
        let cy = rect.midY
        let start = CGPoint(x: cx - dx * halfDiag, y: cy - dy * halfDiag)
        let end = CGPoint(x: cx + dx * halfDiag, y: cy + dy * halfDiag)
        ctx.drawLinearGradient(
            gradient,
            start: start,
            end: end,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    private static func applyGaussianBlur(to image: CGImage, radius: Double) -> CGImage? {
        let input = CIImage(cgImage: image)
        let clamped = input.clampedToExtent()
        let filter = CIFilter.gaussianBlur()
        filter.inputImage = clamped
        filter.radius = Float(max(0.5, min(60.0, radius)))
        guard let output = filter.outputImage?.cropped(to: input.extent) else { return nil }
        return ciContext.createCGImage(output, from: input.extent)
    }
}
